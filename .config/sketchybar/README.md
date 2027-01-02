# sketchybar config

[SketchyBar](https://github.com/FelixKratz/SketchyBar) 2.24 in Lua
([SbarLua](https://github.com/FelixKratz/SbarLua), `~/.local/share/sketchybar_lua/sketchybar.so`).
`~/.config/sketchybar` is a stow symlink to this folder.

## Structure

- `sketchybarrc` → `helpers/init.lua` (SbarLua path, `make` for the C helpers) → `init.lua`:
  `bar.lua`, `default.lua`, `wake_log.lua`, `items/`, `display_watch.lua`.
- `wake_log.lua` (temporary): timestamped lines in `~/.cache/sketchybar/wake.log` for sleep, wake and
  display changes and the handlers they start (spaces, battery, Bluetooth, display_watch).
- **Two layouts**: `sbl top|left|toggle` (`layout.sh`) or right click on the Apple logo; state in
  the gitignored file `layout`. `display_watch.lua` runs `layout.sh auto` at load and on
  display changes: it puts the bar on the built-in display, or on the main one while the built-in
  is off (lid closed), and when the bar moved (gitignored `bar_display`), picks top for the
  built-in, left for any other. 3 s after the last display change it runs
  `display_check.sh`, which restarts sketchybar when its display count differs from AeroSpace's
  (stale display data, see Known limits). The bar shows only on that display; `layout.sh` sets
  AeroSpace's `gaps.outer.left`/`top` for it (from the bar's thickness and distance to the screen's edge in
  `settings.lua`).
  - Top: horizontal bar. Left: vertical bar (`settings.bar_width`, cells `settings.cell_width`;
    narrow, so texts of more than an icon take two lines). Position `left` stacks from the top, `right` from
    the bottom; `width` is the vertical extent. Brackets don't work here; items draw their own
    backgrounds. Popups open to the right.
  - **Live switch, no reload**: `layout.sh` triggers `layout_switch`; `helpers/layout.lua`
    re-applies the appliers each item file registers
    with `layout.on(fn(left))`; the items are the same in both layouts. An applier
    must set every property it sets for one layout also for the other; check with
    `tools/offline.sh switch` and on the bar with `tools/item_diff.sh`: a fresh load in a layout (`echo top > layout`, `tools/reload.sh`) and a
    switch to it (`sketchybar --trigger layout_switch LAYOUT=top`) must dump the same, apart
    from the order (items added after the load come last) and the `icon.width` / `label.width`
    of texts without a fixed width (they follow the text).
- **Look**: flat powerline segments like the oh-my-posh prompt, in Ghostty's font (`settings.lua`).
  `helpers/segment.lua` draws the right side: one item per segment, its icon is the arrow (an image, `pixel_art.write_tip`), its label the text;
  `segment.tail` adds segments after the spaces (agents);
  a segment is quiet (`colors.strip`) or takes a color when something needs attention. On the left bar the arrows point
  down from the top and up from the bottom: images at the top edge of each cell (`segment.edge`, drawn by
  `pixel_art.write_edge`). Icons are Nerd Font glyphs
  (`icons.lua`). The top bar's background is opaque, or on the built-in display an image that fades out toward the notch
  (`settings.notch_width`, `notch_fade`); the left bar is invisible, its background is the item `panel`,
  faded out in the middle (`left_gap`, `left_fade`; both: `items/panel.lua`).
- **Popups on another display**: sketchybar draws popups only on the active display, so opening one first focuses
  the bar's display (`helpers/bar_display.lua`).
- **Colors** follow the Ghostty theme selected with `theme` (see the repo's AGENTS.md):
  `colors.lua` maps roles (`fg`, `dim`, `accent`, alert levels, `blue`, `magenta`, `cyan`, `bg2`, `strip`,
  `popup`) to ANSI slots. Items use roles, never hex. `theme NAME` reloads the bar; after editing a theme file run `theme --apply`.
- **Popups** close when the mouse leaves item and popup (`mouse.exited.global`) or another display becomes the active one. Their rows
  exist only while the popup is open (`helpers/popup.lua`). From the shell: `sketchybar --trigger popup_toggle ITEM=<item>` toggles the
  popup of `apple`, `front_app`, `spaces.<name>`, `calendar`, `widgets.battery`, `widgets.wifi`,
  `widgets.bluetooth`, `widgets.memory` or `widgets.amphetamine`; `sketchybar --trigger
  app_menu_unfold MENU=<n>` unfolds a menu in the open popup of `front_app`.
- **Helpers** (built into gitignored `bin/` in the background of every load, if changed): `menus` (`-l` lists the front app's menus,
  `-e` the entries of one, `-p` presses an entry, `-s N|owner,name` clicks a menu or menu bar extra, `-x` lists or presses the entries of an app's own extra; since macOS 26 third-party extras
  are `Control Centre,<name>` and are found by position in the other apps), the event provider
  `system_load` (sends CPU, GPU, memory and network as the event `load_update`; `system_load - 5` prints them), `focus_display` (takes the focus on the bar's display while a popup is open above an empty workspace: without a window
  there macOS would not make the display active, and the popup would stay invisible), the Swift app `wifi_scan` (runs in the background, pushes Wi-Fi changes).
- `sketchybar …` and `tools/{barshot,reload,item_diff,item_geom}.sh` are sandbox-excluded in Claude's
  settings: run them bare (one call, no chain), spelled `~/.config/sketchybar/tools/<name>.sh`
  (another path runs sandboxed, where `sketchybar` calls fail silently). The other helpers need
  a run outside the sandbox. Open a popup for a screenshot with `popup_toggle` (see Popups).
- `sketchybar --query bar` prints `position` only as top/bottom, and item `bounding_rects` stay
  horizontal on the left bar: judge layout behaviour on screen or in the source (v2.24.1
  `src/bar.c`, `bar_calculate_bounds_left_right`).
- **Checking a change without the bar**: `tools/offline.sh` runs the config on a stand-in for SbarLua and compares a fresh load
  with a live layout switch, and opens and closes every popup in both layouts. The pre-commit hook runs it on staged changes.
  It does not know what sketchybar draws.
- **Checking a change on screen** (gaps, widths, sizes, refactors): use `tools/` before writing own
  scripts. Crop screenshots with `magick … -crop WxH+X+Y +repage`.
  - `reload.sh`: reload and wait until the items are back (a screenshot, `--set` or `--query` right
    after a bare `--reload` sees an empty or half-built bar).
  - `barshot.sh [name.png]`: screenshot of only the bar and open popups (bounding box of
    sketchybar's windows via `bar_rect.swift`) into `~/cowork/scratchpad/sketchybar/`.
  - `item_diff.sh dump|cmp`: every item's properties before/after a refactor, per layout.
  - `item_geom.sh`: window x, paddings and widths of the right-side items. `speedtest.sh`: cost.

## Items

| Item | Shows | Interactions |
|---|---|---|
| Apple (`apple.lua`, `apple_menu.lua`) | Apple logo | left: pixel-art menu (Settings, Force Quit, Restart, Shut Down, Apple menu) and theme picker ("Theme: NAME" row unfolds the own themes in `~/.config/ghostty/themes`, click runs `theme NAME`); right: switch layout |
| Front app (`front_app.lua`, `app_menu.lua`) | app name (left bar: its icon) | left: popup with the app's menus, a click unfolds one (first 30 entries), a click on an entry runs it; submenus and "Show all…" open the native menu; right: native app menu |
| Spaces (`spaces.lua`) | one cell per AeroSpace workspace: its name, then its apps' icons | click: switch workspace; right: window list |
| Load (`load.lua`, `memory_popup.lua`) | network rates, memory available, CPU; GPU only from 80 %. Sent every 5 s by the helper `system_load`; colored above warning levels | click on the memory: popup like oMLX's Memory panel: used / total, bar and values of wired, apps, compressed and available memory (from the same event), and the 5 programs using the most, without macOS's own, their processes summed (`helpers/memory_top.py`, once per opening) |
| Agents (`agents.lua`) | after the spaces, set apart by a robot on its own color: the coding agents in Rex (or herdr: `multiplexer` in `agents.lua`), polled every 5 s, a cell with the number for each state: asking something (larger, `colors.alert`: red in every theme), finished in the last 30 minutes and not yet looked at (green), working | click: go to an agent of that state (Rex: needs its Remote Control), again for the next one |
| Next event (`next_event.lua`) | between Amphetamine and the load, on its calendar's color (`calendar_colors`; others blue): title (top bar only; `+1` for a further event in that time) and time left of today's next event, from 90 minutes before; yellow in the last 10; hidden otherwise | click: the calendar's popup |
| Amphetamine (`helpers/amphetamine.sh`) | cup (dim: no session), time left of a timed session; state polled every 30 s | left: popup with session state, start (durations) / end, Amphetamine's own menu; right: toggle a session |
| Bluetooth | state icon | popup: paired devices (click connects), power toggle, Bluetooth menu |
| Wi-Fi | icon: slash dim when off, red when not connected; connected: accent / fg / yellow / orange by signal | left: native Wi-Fi menu; right: SSID, hostname, IP, mask, router (click copies), eduVPN's state (click connects through the app's menu bar menu, `helpers/eduvpn_connect.sh`, or disconnects; right click opens the app) |
| eduVPN (`wifi.lua`) | icon beside Wi-Fi, only while the eduVPN app's VPN is connected; polled every 5 s (`scutil --nc list`) | popup: disconnect, open the app |
| Battery | charge icon and % (color by charge, Low Power Mode) | popup: remaining time, energy mode switch |
| Calendar (`calendar.lua`, `calendar_popup.lua`) | date and time | popup: world map with day/night, local/UTC/CT clocks, today's events |

## Requirements

- Fonts, SbarLua and the `brew` packages below: `~/.dotfiles/install.sh --mac=base`.
- Fonts: MesloLGS Nerd Font; `sketchybar-app-font` v3.0.20 in `~/Library/Fonts` (matches
  `helpers/app_icons.lua`).
- Accessibility for sketchybar / `menus` (menus, Force Quit, Control Centre menus).
- Automation permission for Amphetamine (asked at the first status poll, right after the load) and
  System Events (`layout.sh` hides the menu bar; without it the layout still switches).
- Location Services for `WifiScan.app` (SSIDs; without it the icon shows "not connected"): run once
  `open -W ~/.config/sketchybar/helpers/wifi_scan/bin/WifiScan.app --args --authorize`
  (details: `helpers/wifi_scan/README.md`).
- Command Line Tools (`cc`, `swiftc`): the helpers are built on first load.
- `brew install ical-buddy blueutil` (calendar events, Bluetooth).
- Energy mode switch: sudoers rule `/etc/sudoers.d/sketchybar-powermode` with
  `<user> ALL=(root) NOPASSWD: /usr/bin/pmset -b powermode [012]`.
- AeroSpace's `exec-on-workspace-change` hook (in `aerospace.toml`) for the spaces item.

## Known limits

- **Item count**: sketchybar keeps one window per item, hidden items and popup rows included,
  and destroys and recreates all of them on every wake and display change, several times per
  wake (v2.24.1 `bar_manager_display_changed`, `bar_draw`). With 136 items one such rebuild took
  1–2 s around wake, during which the bar does not answer. So items exist only while needed:
  popup rows only while the popup is open.
  `sketchybar --query bar | jq '.items | length'`: 44.
- No alias items: sketchybar captures an alias's image every second on its main thread, and
  around wake and unlock single captures took up to a minute (Amphetamine was one until
  2026-12).
- Setting a background `color` turns its `drawing` on: to hide one, set `drawing = false` in a
  later `set`, or leave the color.
- An item added with empty properties (`{}`) breaks the batched config at load: its empty
  `--set` swallows the next command. The pre-commit hook flags it.
- Lua code runs on sketchybar's event loop: a blocking `io.popen` / `os.execute` in a handler
  stalls the bar (a profiling run with `io.popen` ended in a crash). Use `sbar.exec`; the pre-commit
  hook flags added calls unless the line says `-- blocking: <reason>` (load-time setup).
- After a wake or display change sketchybar can keep stale display data (left bar stretched over
  the screen edge; once one display sized like the other one). A reload keeps it; a restart
  (`brew services restart sketchybar`) fixes it. `display_check.sh` does that automatically when
  the display count is wrong (at most once a minute, logged to `wake.log`); a wrong size with the
  right count is not detected.
- Hardcoded: interface `en0`, localized menu aliases (`Control Centre,WiFi`, `...,Bluetooth`).
- Layout quirks (2.24, found by trial; mostly left bar):
  - Items are centred on the whole bar thickness, including a part overhanging the screen edge.
  - An item's background ends with its content (icon + label widths and their paddings).
  - A text background spans the fixed width plus its paddings and always reaches the cell's right
    edge; move it inside with `background.x_offset` and the text along with a negative `padding_left`
    (`items/spaces.lua`).
  - An alias's background is as wide as the captured image, which changes with the app's text;
    pad it with empty icon/label widths. `alias.scale` scales it.
- Spaces: workspaces are read at load; new ones appear after a reload. Bluetooth connect from the
  popup is untested.
