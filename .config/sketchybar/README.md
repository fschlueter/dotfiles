# sketchybar config

[SketchyBar](https://github.com/FelixKratz/SketchyBar) 2.24 in Lua
([SbarLua](https://github.com/FelixKratz/SbarLua), `~/.local/share/sketchybar_lua/sketchybar.so`).
`~/.config/sketchybar` is a stow symlink to this folder.

## Structure

- `sketchybarrc` → `helpers/init.lua` (SbarLua path, `make` for the C helpers) → `init.lua`:
  `bar.lua`, `default.lua`, `wake_log.lua`, `items/`, `theme_watch.lua`, `display_watch.lua`.
- `wake_log.lua` (temporary): timestamped lines in `~/.cache/sketchybar/wake.log` for sleep, wake and
  display changes and the handlers they start (spaces, battery, Bluetooth, display_watch).
- **Two layouts**: `sbl top|left|toggle` (`layout.sh`) or right click on the Apple logo; state in
  the gitignored file `layout`. `display_watch.lua` runs `layout.sh auto` at load and on
  display changes: it puts the bar on the built-in display, or on the main one while the built-in
  is off (lid closed), and when the bar moved (gitignored `bar_display`), picks top for the
  built-in, left for any other. 3 s after the last display change it runs
  `display_check.sh`, which restarts sketchybar when its display count differs from AeroSpace's
  (stale display data, see Known limits). The bar shows only on that display; `layout.sh` sets
  AeroSpace's `gaps.outer.left`/`top` for it (bar thickness `bar_width`/`bar_height` in
  `settings.lua`).
  - Top: horizontal bar. Left: vertical bar (`settings.bar_width`, cells `settings.cell_width`;
    `helpers/cell.lua` stacks icon above label). Position `left` stacks from the top, `right` from
    the bottom; `width` is the vertical extent. Brackets don't work here; items draw their own
    backgrounds. Popups open to the right.
  - **Live switch, no reload**: `layout.sh` triggers `layout_switch`; `helpers/layout.lua`
    re-applies the layout defaults (`default.lua`) and the appliers each item file registers
    with `layout.on(fn(left))`. Most items serve both layouts (the load and network graphs are
    one item per graph, `helpers/graph_style.lua`); the top bar's brackets are added and removed
    on a switch (`layout.top_only`), not hidden (see Known limits, item count). An applier
    must set every property it sets for one layout also for the other; check with
    `tools/item_diff.sh`: a fresh load in a layout (`echo top > layout`, `tools/reload.sh`) and a
    switch to it (`sketchybar --trigger layout_switch LAYOUT=top`) must dump the same, apart
    from the order (items added after the load come last) and the `icon.width` / `label.width`
    of texts without a fixed width (they follow the text).
- `bar.lua`: the top bar overhangs the screen's top edge, so its rounded corners show on the other
  three sides; the left bar floats 6 pt from the left screen edge and 6 pt below the unfolded macOS menu bar
  (`settings.menu_bar_height`; sketchybar applies this offset at both ends, so the bottom gap
  matches); items are centred on the whole bar, so an overhang would push them off the visible centre.
- **Popups on another display**: sketchybar draws popups only on the active display, so opening one first focuses
  the bar's display (`helpers/bar_display.lua`).
- **Colors** follow the Ghostty theme selected with `theme` (see the repo's AGENTS.md):
  `colors.lua` maps roles (`fg`, `dim`, `accent`, alert levels, `blue`, `bg1`, `bg2`, `bar`,
  `popup`) to ANSI slots. Items use roles, never hex. `theme_watch.lua` reloads on theme changes.
- **Popups** close when the mouse leaves item and popup (`mouse.exited.global`). Their rows
  exist only while the popup is open (`helpers/popup.lua`; the spaces' window list has its own
  code for it). From the shell: `sketchybar --trigger popup_toggle ITEM=<item>` toggles the
  popup of `apple`, `calendar`, `widgets.battery`, `widgets.volume`, `widgets.wifi`,
  `widgets.bluetooth` or `widgets.amphetamine`; `sketchybar --trigger swap_menus_and_spaces`
  the top bar's menu row.
- **Helpers** (built into gitignored `bin/` on every load): `menus` (`-l`/`-L` list the front app's
  menus, `-s N|owner,name` clicks a menu or menu bar extra; since macOS 26 third-party extras
  are `Control Centre,<name>` and are found by position in the other apps), event providers `cpu_load`,
  `network_load`, the Swift app `wifi_scan` (runs in the background, pushes Wi-Fi changes).
- `sketchybar …` and `tools/{barshot,reload,item_diff,item_geom}.sh` are sandbox-excluded in Claude's
  settings: run them bare (one call, no chain), spelled `~/.config/sketchybar/tools/<name>.sh`
  (another path runs sandboxed, where `sketchybar` calls fail silently). The other helpers need
  a run outside the sandbox. Open a popup for a screenshot with `popup_toggle` (see Popups).
- `sketchybar --query bar` prints `position` only as top/bottom, and item `bounding_rects` stay
  horizontal on the left bar: judge layout behaviour on screen or in the source (v2.24.1
  `src/bar.c`, `bar_calculate_bounds_left_right`).
- **Checking a change on screen** (gaps, widths, sizes, refactors): use `tools/` before writing own
  scripts. Crop screenshots with `magick … -crop WxH+X+Y +repage`.
  - `reload.sh`: reload and wait until the items are back (a screenshot, `--set` or `--query` right
    after a bare `--reload` sees an empty or half-built bar).
  - `barshot.sh [name.png]`: screenshot of only the bar and open popups (bounding box of
    sketchybar's windows via `bar_rect.swift`) into `~/cowork/scratchpad/sketchybar/`.
  - `bg_runs.sh`: background boxes and gaps in one screenshot row (top bar);
    `cell_rows.sh`: the same along one column (left bar: cell heights and vertical gaps).
  - `item_diff.sh dump|cmp`: every item's properties before/after a refactor, per layout.
  - `item_geom.sh`: window x, paddings and widths of the right-side items. `speedtest.sh`: cost.

## Items

| Item | Shows | Interactions |
|---|---|---|
| Apple (`apple.lua`, `apple_menu.lua`) | Apple logo | left: pixel-art menu (Settings, Force Quit, Restart, Shut Down, Apple menu) and theme picker ("Theme: NAME" row unfolds the own themes in `~/.config/ghostty/themes`, click runs `theme NAME`); right: switch layout |
| Front app (`front_app.lua`, `menus.lua`) | app icon (+ name on top) with accent underline | top: left click swaps the name for the app's menu row, aligned with the native menus (`menus -L`); right click / left bar: native app menu |
| Spaces (`spaces.lua`, WIP) | one cell per AeroSpace workspace: its name, then its apps' icons | click: switch workspace |
| Calendar (`calendar.lua`, `calendar_popup.lua`) | date and time | popup: world map with day/night, local/UTC/CT clocks, today's events |
| Battery | charge icon and % (color by charge, Low Power Mode) | popup: remaining time, energy mode switch |
| Volume | speaker icon (dim when muted) | popup: apps playing audio (click focuses); right: Sound settings; scroll: volume |
| Wi-Fi | icon: slash dim when off, red when not connected; connected: accent / fg / yellow / orange by signal | left: native Wi-Fi menu; right: SSID, hostname, IP, mask, router (click copies) (top bar; left bar: see the note below the table) |
| Bluetooth (WIP) | state icon | popup: paired devices (click connects), power toggle, Bluetooth menu |
| Load (`cpu.lua`, `load_graph.lua`, `network.lua`) | CPU, GPU, memory and network graphs, colored by load / traffic | click toggles compact mode in both layouts (`compact.lua`: name and value only, the left bar as cells; state in the gitignored file `compact`) |
| Amphetamine (`helpers/amphetamine.sh`) | cup (dim: no session), time left of a timed session; state polled every 30 s | left: popup with session state, start (durations) / end, Amphetamine's own menu; right: toggle a session |

> **Left bar: Wi-Fi and Bluetooth share one cell (Wi-Fi left, Bluetooth right), and every click
> lands on Bluetooth** (it lies over Wi-Fi; sketchybar gives no click position). The mouse
> buttons follow the icons: **left click = native Wi-Fi menu (with a modifier, e.g. ⌥: Wi-Fi
> details), right click = Bluetooth popup.** Bluetooth forwards the left clicks via the events
> `wifi_menu` / `wifi_details` (`items/widgets/bluetooth.lua`, `wifi.lua`).

Not loaded: `control.lua` (Control Center alias).

## Requirements

- Fonts, SbarLua and the `brew` packages below: `~/.dotfiles/install.sh --mac=base`.
- Fonts: SF Pro / SF Mono; `sketchybar-app-font` v3.0.20 in `~/Library/Fonts` (matches
  `helpers/app_icons.lua`); Hack Nerd Font (Bluetooth glyphs).
- Accessibility for sketchybar / `menus` (menus, Force Quit, Control Centre menus).
- Automation permission for Amphetamine (asked at the first status poll, right after the load).
- Location Services for `WifiScan.app` (SSIDs; without it the icon shows "not connected"): run once
  `open -W ~/.config/sketchybar/helpers/wifi_scan/bin/WifiScan.app --args --authorize`
  (details: `helpers/wifi_scan/README.md`).
- Command Line Tools (`cc`, `swiftc`): volume's app resolver and `wifi_scan` are built on first load.
- `brew install ical-buddy blueutil` (calendar events, Bluetooth).
- Energy mode switch: sudoers rule `/etc/sudoers.d/sketchybar-powermode` with
  `<user> ALL=(root) NOPASSWD: /usr/bin/pmset -b powermode [012]`.
- AeroSpace's `exec-on-workspace-change` hook (in `aerospace.toml`) for the spaces item.

## Known limits

- **Item count**: sketchybar keeps one window per item, hidden items and popup rows included,
  and destroys and recreates all of them on every wake and display change, several times per
  wake (v2.24.1 `bar_manager_display_changed`, `bar_draw`). With 136 items one such rebuild took
  1–2 s around wake, during which the bar does not answer. So items exist only while needed:
  popup rows while the popup is open, the top bar's brackets in the top layout, the menu row
  while shown. `sketchybar --query bar | jq '.items | length'`: 51 on the left bar, 56 on top.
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
- The top bar's right-side gaps (10 pt) come from per-item padding widths; re-measure when a
  background changes size.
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
