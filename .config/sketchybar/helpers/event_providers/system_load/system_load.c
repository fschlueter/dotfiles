// Reads CPU, GPU, memory and network every few seconds and sends them to sketchybar as one event.
// Usage: system_load EVENT SECONDS   (EVENT "-": print the values instead)
// Variables, each left out while it cannot be read:
//   CPU, GPU                         load in %
//   WIRED, APP, COMPRESSED, TOTAL    memory in bytes; app = anonymous - purgeable, as in Activity Monitor
//   DOWN, UP                         rates of INTERFACE in bytes/s
// CPU, DOWN and UP are means since the previous reading, so the first event has none.
#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <net/if.h>
#include <net/if_dl.h>
#include <net/route.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/sysctl.h>
#include <time.h>
#include <unistd.h>
#include "../sketchybar.h"

#define INTERFACE "en0"

static char g_message[512];

static void append(const char* format, ...) {
  size_t length = strlen(g_message);
  va_list args;
  va_start(args, format);
  vsnprintf(g_message + length, sizeof(g_message) - length, format, args);
  va_end(args);
}

static void add_cpu(void) {
  static host_cpu_load_info_data_t last;
  static bool has_last = false;
  host_cpu_load_info_data_t now;
  mach_msg_type_number_t count = HOST_CPU_LOAD_INFO_COUNT;
  if (host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, (host_info_t)&now, &count) != KERN_SUCCESS) return;
  // unsigned differences: right also when a tick counter wraps around
  uint32_t user = now.cpu_ticks[CPU_STATE_USER] - last.cpu_ticks[CPU_STATE_USER];
  uint32_t system = now.cpu_ticks[CPU_STATE_SYSTEM] - last.cpu_ticks[CPU_STATE_SYSTEM];
  uint32_t idle = now.cpu_ticks[CPU_STATE_IDLE] - last.cpu_ticks[CPU_STATE_IDLE];
  double total = (double)user + system + idle;
  if (has_last && total > 0) append(" CPU=%d", (int)(100.0 * ((double)user + system) / total));
  last = now;
  has_last = true;
}

static void add_memory(void) {
  vm_statistics64_data_t vm;
  mach_msg_type_number_t count = HOST_VM_INFO64_COUNT;
  uint64_t total = 0;
  size_t size = sizeof(total);
  if (host_statistics64(mach_host_self(), HOST_VM_INFO64, (host_info64_t)&vm, &count) != KERN_SUCCESS
      || sysctlbyname("hw.memsize", &total, &size, NULL, 0) != 0) return;
  uint64_t page = vm_kernel_page_size;
  uint64_t app = vm.internal_page_count > vm.purgeable_count ? vm.internal_page_count - vm.purgeable_count : 0;
  append(" WIRED=%llu APP=%llu COMPRESSED=%llu TOTAL=%llu",
         vm.wire_count * page, app * page, vm.compressor_page_count * page, total);
}

// The first accelerator that reports a utilization
static void add_gpu(void) {
  io_iterator_t iterator;
  if (IOServiceGetMatchingServices(MACH_PORT_NULL, IOServiceMatching("IOAccelerator"), &iterator) != KERN_SUCCESS) return;
  io_object_t service;
  bool found = false;
  while (!found && (service = IOIteratorNext(iterator))) {
    CFDictionaryRef statistics = IORegistryEntryCreateCFProperty(service, CFSTR("PerformanceStatistics"),
                                                                 kCFAllocatorDefault, 0);
    if (statistics && CFGetTypeID(statistics) == CFDictionaryGetTypeID()) {
      CFNumberRef number = CFDictionaryGetValue(statistics, CFSTR("Device Utilization %"));
      int load;
      if (number && CFGetTypeID(number) == CFNumberGetTypeID() && CFNumberGetValue(number, kCFNumberIntType, &load)) {
        append(" GPU=%d", load);
        found = true;
      }
    }
    if (statistics) CFRelease(statistics);
    IOObjectRelease(service);
  }
  IOObjectRelease(iterator);
}

// Byte counters of INTERFACE (64 bit, unlike those of getifaddrs)
static bool read_network(uint64_t* in, uint64_t* out) {
  static char* buffer = NULL;
  static size_t size = 0;
  int mib[6] = { CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, (int)if_nametoindex(INTERFACE) };
  size_t length = 0;
  // the list also holds every address of the interface, so its size varies
  if (!mib[5] || sysctl(mib, 6, NULL, &length, NULL, 0) != 0) return false;
  if (length > size) {
    char* larger = realloc(buffer, length);
    if (!larger) return false;
    buffer = larger;
    size = length;
  }
  length = size;
  if (sysctl(mib, 6, buffer, &length, NULL, 0) != 0) return false;
  for (char* next = buffer; next + sizeof(struct if_msghdr) <= buffer + length;) {
    struct if_msghdr* header = (struct if_msghdr*)next;
    if (header->ifm_type == RTM_IFINFO2) {
      struct if_msghdr2* info = (struct if_msghdr2*)header;
      *in = info->ifm_data.ifi_ibytes;
      *out = info->ifm_data.ifi_obytes;
      return true;
    }
    if (!header->ifm_msglen) break;
    next += header->ifm_msglen;
  }
  return false;
}

static void add_network(void) {
  static uint64_t last_in, last_out;
  static double last_time = 0;
  uint64_t in, out;
  if (!read_network(&in, &out)) return;
  struct timespec now;
  clock_gettime(CLOCK_REALTIME, &now); // goes on during sleep
  double time = now.tv_sec + now.tv_nsec / 1e9;
  if (last_time > 0 && time > last_time) {
    // the counters can restart (interface down and up): 0 then
    double seconds = time - last_time;
    append(" DOWN=%.0f UP=%.0f", in > last_in ? (in - last_in) / seconds : 0.0,
           out > last_out ? (out - last_out) / seconds : 0.0);
  }
  last_in = in;
  last_out = out;
  last_time = time;
}

int main(int argc, char** argv) {
  float seconds;
  if (argc < 3 || sscanf(argv[2], "%f", &seconds) != 1 || seconds <= 0) {
    fprintf(stderr, "Usage: %s EVENT|- SECONDS\n", argv[0]);
    return 1;
  }
  bool print = strcmp(argv[1], "-") == 0;
  alarm(0); // SbarLua's exec sets one, which would end this after 60 s

  if (!print) {
    append("--add event %s", argv[1]);
    sketchybar(g_message);
  }
  for (;;) {
    g_message[0] = '\0';
    append("--trigger %s", argv[1]);
    add_cpu();
    add_gpu();
    add_memory();
    add_network();
    if (print) {
      puts(g_message);
      fflush(stdout);
    } else {
      sketchybar(g_message); // exits when sketchybar is gone
    }
    usleep(seconds * 1000000);
  }
}
