#include <Carbon/Carbon.h>

void ax_init() {
  const void *keys[] = { kAXTrustedCheckOptionPrompt };
  const void *values[] = { kCFBooleanTrue };

  CFDictionaryRef options;
  options = CFDictionaryCreate(kCFAllocatorDefault,
                               keys,
                               values,
                               sizeof(keys) / sizeof(*keys),
                               &kCFCopyStringDictionaryKeyCallBacks,
                               &kCFTypeDictionaryValueCallBacks     );

  bool trusted = AXIsProcessTrustedWithOptions(options);
  CFRelease(options);
  if (!trusted) exit(1);
}

void ax_perform_click(AXUIElementRef element) {
  if (!element) return;
  AXUIElementPerformAction(element, kAXCancelAction);
  usleep(150000);
  AXUIElementPerformAction(element, kAXPressAction);
}

CFStringRef ax_get_title(AXUIElementRef element) {
  CFTypeRef title = NULL;
  AXError error = AXUIElementCopyAttributeValue(element,
                                                kAXTitleAttribute,
                                                &title            );

  if (error != kAXErrorSuccess) return NULL;
  return title;
}

// The children of an element, or NULL (to release)
static CFArrayRef ax_children(AXUIElementRef element) {
  CFTypeRef children = NULL;
  AXUIElementCopyAttributeValue(element, kAXChildrenAttribute, &children);
  return children;
}

// The menus of the app's menu bar (0: Apple menu), or NULL (to release)
static CFArrayRef ax_get_menus(AXUIElementRef app) {
  CFTypeRef menubar = NULL;
  AXUIElementCopyAttributeValue(app, kAXMenuBarAttribute, &menubar);
  if (!menubar) return NULL;
  CFArrayRef menus = ax_children(menubar);
  CFRelease(menubar);
  return menus;
}

// Menu number id, or NULL (to release)
static AXUIElementRef ax_get_menu(AXUIElementRef app, int id) {
  CFArrayRef menus = ax_get_menus(app);
  if (!menus) return NULL;
  AXUIElementRef menu = NULL;
  if (id >= 0 && id < CFArrayGetCount(menus))
    menu = (AXUIElementRef)CFRetain(CFArrayGetValueAtIndex(menus, id));
  CFRelease(menus);
  return menu;
}

void ax_open_menu(AXUIElementRef app, int id) {
  AXUIElementRef menu = ax_get_menu(app, id);
  if (!menu) return;
  ax_perform_click(menu);
  CFRelease(menu);
}

// The entries of a menu of the menu bar, or NULL (to release)
static CFArrayRef ax_get_entries(AXUIElementRef menu) {
  CFArrayRef entries = NULL;
  CFArrayRef children = ax_children(menu); // one AXMenu
  if (children) {
    if (CFArrayGetCount(children) > 0) entries = ax_children(CFArrayGetValueAtIndex(children, 0));
    CFRelease(children);
  }
  return entries;
}

// Copies a string value with tabs and newlines as spaces; false if it is no string or an empty one
static bool to_text(CFTypeRef value, char* buffer, size_t size) {
  if (!value || CFGetTypeID(value) != CFStringGetTypeID()
      || !CFStringGetCString(value, buffer, size, kCFStringEncodingUTF8)) return false;
  for (char* c = buffer; *c; c++) if (*c == '\t' || *c == '\n' || *c == '\r') *c = ' ';
  return buffer[0] != '\0';
}

// Prints the app's pid, then "<id><TAB><title>" per menu, without the Apple menu
void ax_print_menus(AXUIElementRef app) {
  pid_t pid = 0;
  AXUIElementGetPid(app, &pid);
  printf("%d\n", pid);
  CFArrayRef menus = ax_get_menus(app);
  if (!menus) return;
  for (CFIndex id = 1; id < CFArrayGetCount(menus); id++) {
    CFStringRef title = ax_get_title(CFArrayGetValueAtIndex(menus, id));
    char text[256];
    if (to_text(title, text, sizeof(text))) printf("%ld\t%s\n", id, text);
    if (title) CFRelease(title);
  }
  CFRelease(menus);
}

// Prints up to max entries of a menu as "<index><TAB><flags><TAB><shortcut><TAB><title>"; flags: e enabled,
// s has a submenu, m marked. Left out: separators and the variants shown while Option is held.
// A last line "more" if there are further entries.
void ax_print_entries(AXUIElementRef app, int id, int max) {
  AXUIElementRef menu = ax_get_menu(app, id);
  if (!menu) return;
  CFArrayRef entries = ax_get_entries(menu);
  const void* names[] = { kAXTitleAttribute, kAXEnabledAttribute, kAXMenuItemCmdCharAttribute,
                          kAXMenuItemCmdModifiersAttribute, kAXMenuItemMarkCharAttribute,
                          kAXMenuItemPrimaryUIElementAttribute, kAXChildrenAttribute };
  CFArrayRef attributes = CFArrayCreate(NULL, names, 7, &kCFTypeArrayCallBacks);
  int printed = 0;
  for (CFIndex i = 0; entries && i < CFArrayGetCount(entries); i++) {
    CFArrayRef values = NULL; // in one request; a missing attribute is an AXValue holding the error
    AXUIElementCopyMultipleAttributeValues(CFArrayGetValueAtIndex(entries, i), attributes, 0, &values);
    if (!values) continue;
    char title[512], key[16], mark[16];
    CFTypeRef enabled = CFArrayGetValueAtIndex(values, 1), mods = CFArrayGetValueAtIndex(values, 3);
    CFTypeRef primary = CFArrayGetValueAtIndex(values, 5), children = CFArrayGetValueAtIndex(values, 6);
    if (to_text(CFArrayGetValueAtIndex(values, 0), title, sizeof(title))
        && (CFGetTypeID(primary) != AXUIElementGetTypeID()
            || CFEqual(primary, CFArrayGetValueAtIndex(entries, i)))) { // else a variant of another entry
      if (printed++ == max) {
        printf("more\n");
        CFRelease(values);
        break;
      }
      bool sub = CFGetTypeID(children) == CFArrayGetTypeID() && CFArrayGetCount(children) > 0;
      int mod = 0;
      if (CFGetTypeID(mods) == CFNumberGetTypeID()) CFNumberGetValue(mods, kCFNumberIntType, &mod);
      bool has_key = to_text(CFArrayGetValueAtIndex(values, 2), key, sizeof(key)) && (unsigned char)key[0] > ' ';
      printf("%ld\t%s%s%s\t", i, enabled == kCFBooleanTrue ? "e" : "", sub ? "s" : "",
             to_text(CFArrayGetValueAtIndex(values, 4), mark, sizeof(mark)) ? "m" : "");
      if (has_key) printf("%s%s%s%s%s", mod & 4 ? "⌃" : "", mod & 2 ? "⌥" : "", mod & 1 ? "⇧" : "",
                          mod & 8 ? "" : "⌘", key);
      printf("\t%s\n", title);
    }
    CFRelease(values);
  }
  CFRelease(attributes);
  if (entries) CFRelease(entries);
  CFRelease(menu);
}

// Brings the app to the front, then presses entry index of a menu if it still has this title (menus can
// change after they were listed); index < 0: opens the menu itself. Returns the exit code.
int ax_press_entry(AXUIElementRef app, int id, int index, char* title) {
  AXUIElementSetAttributeValue(app, kAXFrontmostAttribute, kCFBooleanTrue);
  usleep(100000);
  AXUIElementRef menu = ax_get_menu(app, id);
  if (!menu) return 1;
  int result = 1;
  if (index < 0) {
    ax_perform_click(menu);
    result = 0;
  } else {
    CFArrayRef entries = ax_get_entries(menu);
    if (entries && index < CFArrayGetCount(entries)) {
      AXUIElementRef entry = (AXUIElementRef)CFArrayGetValueAtIndex(entries, index);
      CFStringRef now = ax_get_title(entry);
      char text[512];
      if (to_text(now, text, sizeof(text)) && strcmp(text, title) == 0)
        result = AXUIElementPerformAction(entry, kAXPressAction) == kAXErrorSuccess ? 0 : 1;
      if (now) CFRelease(now);
    }
    if (entries) CFRelease(entries);
  }
  CFRelease(menu);
  return result;
}

// The menu bar extra of app `pid` whose x position matches the window's
// (retained; NULL if none).
AXUIElementRef ax_extra_at(pid_t pid, CGFloat x) {
  AXUIElementRef app = AXUIElementCreateApplication(pid);
  if (!app) return NULL;
  // bounds the wait on a hung app (fallback below asks many apps)
  AXUIElementSetMessagingTimeout(app, 0.25);
  AXUIElementRef result = NULL;
  CFTypeRef extras = NULL;
  CFArrayRef children_ref = NULL;
  if (AXUIElementCopyAttributeValue(app, kAXExtrasMenuBarAttribute, &extras)
        == kAXErrorSuccess
      && AXUIElementCopyAttributeValue(extras,
                                       kAXVisibleChildrenAttribute,
                                       (CFTypeRef*)&children_ref   )
           == kAXErrorSuccess) {
    uint32_t count = CFArrayGetCount(children_ref);
    for (uint32_t i = 0; i < count; i++) {
      AXUIElementRef item = CFArrayGetValueAtIndex(children_ref, i);
      CFTypeRef position_ref = NULL;
      AXUIElementCopyAttributeValue(item, kAXPositionAttribute, &position_ref);
      if (!position_ref) continue;
      CGPoint position = CGPointZero;
      AXValueGetValue(position_ref, kAXValueCGPointType, &position);
      CFRelease(position_ref);
      // The offset is exactly 8 on macOS Sonoma...
      if (fabs(position.x - x) <= 10) {
        result = (AXUIElementRef)CFRetain(item);
        break;
      }
    }
  }
  if (children_ref) CFRelease(children_ref);
  if (extras) CFRelease(extras);
  CFRelease(app);
  return result;
}

static pid_t window_pid(CFDictionaryRef dictionary) {
  CFNumberRef pid_ref = CFDictionaryGetValue(dictionary, kCGWindowOwnerPID);
  int pid = 0;
  if (pid_ref) CFNumberGetValue(pid_ref, kCFNumberIntType, &pid);
  return pid;
}

// alias = "<window owner>,<window name>" as listed by sketchybar.
// Since macOS 26, Control Centre owns the windows of third-party extras while
// the clickable item stays in the app's process: if the owner has no item at
// the window's position, ask every other process that owns a window.
AXUIElementRef ax_get_extra_menu_item(char* alias) {
  pid_t pid = 0;
  CGRect bounds = CGRectNull;
  CFArrayRef window_list = CGWindowListCopyWindowInfo(kCGWindowListOptionAll,
                                                      kCGNullWindowID        );
  char owner_buffer[256];
  char name_buffer[256];
  char buffer[512];
  int window_count = CFArrayGetCount(window_list);
  for (int i = 0; i < window_count; ++i) {
    CFDictionaryRef dictionary = CFArrayGetValueAtIndex(window_list, i);
    if (!dictionary) continue;

    CFStringRef owner_ref = CFDictionaryGetValue(dictionary,
                                                 kCGWindowOwnerName);
    CFStringRef name_ref = CFDictionaryGetValue(dictionary, kCGWindowName);
    CFNumberRef layer_ref = CFDictionaryGetValue(dictionary, kCGWindowLayer);
    CFDictionaryRef bounds_ref = CFDictionaryGetValue(dictionary,
                                                      kCGWindowBounds);

    if (!name_ref || !owner_ref || !layer_ref || !bounds_ref) continue;

    long long int layer = 0;
    CFNumberGetValue(layer_ref, CFNumberGetType(layer_ref), &layer);
    if (layer != 0x19) continue;
    bounds = CGRectNull;
    if (!CGRectMakeWithDictionaryRepresentation(bounds_ref, &bounds)) continue;
    CFStringGetCString(owner_ref,
                       owner_buffer,
                       sizeof(owner_buffer),
                       kCFStringEncodingUTF8);

    CFStringGetCString(name_ref,
                       name_buffer,
                       sizeof(name_buffer),
                       kCFStringEncodingUTF8);
    snprintf(buffer, sizeof(buffer), "%s,%s", owner_buffer, name_buffer);

    if (strcmp(buffer, alias) == 0) {
      pid = window_pid(dictionary);
      break;
    }
  }

  AXUIElementRef result = pid ? ax_extra_at(pid, bounds.origin.x) : NULL;
  if (pid && !result) {
    pid_t tried[512];
    int n_tried = 0;
    tried[n_tried++] = pid;
    for (int i = 0; i < window_count && !result && n_tried < 512; ++i) {
      CFDictionaryRef dictionary = CFArrayGetValueAtIndex(window_list, i);
      if (!dictionary) continue;
      pid_t candidate = window_pid(dictionary);
      bool seen = !candidate;
      for (int j = 0; j < n_tried && !seen; j++) seen = tried[j] == candidate;
      if (seen) continue;
      tried[n_tried++] = candidate;
      result = ax_extra_at(candidate, bounds.origin.x);
    }
  }
  CFRelease(window_list);
  return result;
}

extern int SLSMainConnectionID();
extern void SLSSetMenuBarVisibilityOverrideOnDisplay(int cid, int did, bool enabled);
extern void SLSSetMenuBarInsetAndAlpha(int cid, double u1, double u2, float alpha);
void ax_select_menu_extra(char* alias) {
  AXUIElementRef item = ax_get_extra_menu_item(alias);
  if (!item) return;
  SLSSetMenuBarInsetAndAlpha(SLSMainConnectionID(), 0, 1, 0.0);
  SLSSetMenuBarVisibilityOverrideOnDisplay(SLSMainConnectionID(), 0, true);
  SLSSetMenuBarInsetAndAlpha(SLSMainConnectionID(), 0, 1, 0.0);
  ax_perform_click(item);
  SLSSetMenuBarVisibilityOverrideOnDisplay(SLSMainConnectionID(), 0, false);
  SLSSetMenuBarInsetAndAlpha(SLSMainConnectionID(), 0, 1, 1.0);
  CFRelease(item);
}

extern void _SLPSGetFrontProcess(ProcessSerialNumber* psn);
extern void SLSGetConnectionIDForPSN(int cid, ProcessSerialNumber* psn, int* cid_out);
extern void SLSConnectionGetPID(int cid, pid_t* pid_out);
AXUIElementRef ax_get_front_app() {
  ProcessSerialNumber psn;
  _SLPSGetFrontProcess(&psn);
  int target_cid;
  SLSGetConnectionIDForPSN(SLSMainConnectionID(), &psn, &target_cid);

  pid_t pid;
  SLSConnectionGetPID(target_cid, &pid);
  return AXUIElementCreateApplication(pid);
}

// The menu of an app's first menu bar extra, in groups separated by lines, counted from 0. group < 0: prints
// "<group><TAB><title>" for each enabled entry; else presses the group's first enabled one. Returns the exit code.
int ax_extra_menu(AXUIElementRef app, int group) {
  CFTypeRef bar = NULL;
  AXUIElementCopyAttributeValue(app, kAXExtrasMenuBarAttribute, &bar);
  if (!bar) return 1;
  CFArrayRef extras = ax_children(bar);
  CFRelease(bar);
  if (!extras) return 1;
  CFArrayRef entries = CFArrayGetCount(extras) > 0 ? ax_get_entries(CFArrayGetValueAtIndex(extras, 0)) : NULL;
  int current = 0, result = group < 0 && entries ? 0 : 1;
  for (CFIndex i = 0; entries && i < CFArrayGetCount(entries); i++) {
    AXUIElementRef entry = (AXUIElementRef)CFArrayGetValueAtIndex(entries, i);
    CFStringRef title = ax_get_title(entry);
    char text[512];
    bool is_line = !to_text(title, text, sizeof(text));
    if (title) CFRelease(title);
    if (is_line) {
      current++;
      continue;
    }
    CFTypeRef enabled = NULL;
    AXUIElementCopyAttributeValue(entry, kAXEnabledAttribute, &enabled);
    bool is_enabled = enabled == kCFBooleanTrue;
    if (enabled) CFRelease(enabled);
    if (!is_enabled) continue;
    if (group < 0) printf("%d\t%s\n", current, text);
    else if (current == group) {
      result = AXUIElementPerformAction(entry, kAXPressAction) == kAXErrorSuccess ? 0 : 1;
      break;
    }
  }
  if (entries) CFRelease(entries);
  CFRelease(extras);
  return result;
}

int main (int argc, char **argv) {
  if (argc == 1) {
    printf("Usage: %s -l                         pid and menus of the front app\n"
           "       %s -e pid menu max            entries of a menu\n"
           "       %s -p pid menu [index title]  press an entry, or open the menu\n"
           "       %s -s menu|alias              open a menu of the front app, or a menu bar extra\n"
           "       %s -x pid [group]             entries of an app's own menu bar extra, or press a group's first\n",
           argv[0], argv[0], argv[0], argv[0], argv[0]);
    exit(0);
  }
  ax_init();
  if (strcmp(argv[1], "-l") == 0) {
    AXUIElementRef app = ax_get_front_app();
    if (!app) return 1;
    ax_print_menus(app);
    CFRelease(app);
  } else if (argc >= 4 && (strcmp(argv[1], "-e") == 0 || strcmp(argv[1], "-p") == 0)) {
    AXUIElementRef app = AXUIElementCreateApplication(atoi(argv[2]));
    if (!app) return 1;
    AXUIElementSetMessagingTimeout(app, 2);
    int id = atoi(argv[3]), result = 0;
    if (argv[1][1] == 'e') ax_print_entries(app, id, argc > 4 ? atoi(argv[4]) : 1000);
    else result = ax_press_entry(app, id, argc > 5 ? atoi(argv[4]) : -1, argc > 5 ? argv[5] : NULL);
    CFRelease(app);
    return result;
  } else if (argc >= 3 && strcmp(argv[1], "-x") == 0) {
    AXUIElementRef app = AXUIElementCreateApplication(atoi(argv[2]));
    if (!app) return 1;
    AXUIElementSetMessagingTimeout(app, 2);
    int result = ax_extra_menu(app, argc > 3 ? atoi(argv[3]) : -1);
    CFRelease(app);
    return result;
  } else if (argc == 3 && strcmp(argv[1], "-s") == 0) {
    int id = 0;
    if (sscanf(argv[2], "%d", &id) == 1) {
      AXUIElementRef app = ax_get_front_app();
      if (!app) return 1;
      ax_open_menu(app, id);
      CFRelease(app);
    } else ax_select_menu_extra(argv[2]);
  }
  return 0;
}
