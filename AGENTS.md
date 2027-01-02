# Dotfiles

Personal shell/app config for macOS (primary) and Linux servers. See `README.md` for the file table and install steps.

## Layout and stow

- The repo root is one GNU Stow package mirroring `$HOME`; `install.sh` (idempotent) runs `stow --restow --target=$HOME .`.
- To add a config, put it at its home-relative path and re-run `~/.dotfiles/install.sh` (exactly this form, no `cd`/chain: only it runs outside Claude's sandbox, which blocks writes to `$HOME`). Files that must not be linked go in `.stow-local-ignore` (Perl regexes; it replaces stow's defaults, so git files are listed too).
- Runtime state is gitignored and stow-ignored (e.g. `.config/ghostty/theme.ghostty`, `.config/yazi/plugins/`).
- Zsh plugins are git submodules in `.zsh/plugins/`; `.config/herdr/plugins/herdr-radar` is one too (my fork, branch `hide-old`; update steps: README, herdr-radar).
- A new Mac: `install.sh --mac[=base]` runs `brew/Brewfile.*` and `macos/setup.sh` (bash 3.2; every step safe to re-run, with a dry run through `run`). Steps that need a login, a permission dialog or sudo go into `SETUP.md`. A new Homebrew package goes into a Brewfile (`brew-drift` reports what is in none), a changed macOS setting into `step_defaults`.

## Platforms and hosts

Code should work on macOS and Linux; gate OS-specific parts with `$OSTYPE`. Hosts differ through profiles, not branches: `.env/host` selects `.env/hosts/<profile>` (`$DOTFILES_HOST` > `~/.config/dotfiles/host` > FQDN (`hostname -f`) > OS default `darwin`/`linux`). Profiles set `DOTFILES_STOW_IGNORE` (stow `--ignore` regexes without a leading `^/`, used by `install.sh`) and `DOTFILES_NVIM_AI` (AI nvim plugins, read by `lua/config/dotfiles.lua`; plugins use `cond`, not `enabled`, so `lazy-lock.json` keeps their pins). Put host-specific values in a profile, never in shared files, and keep profiles bash-compatible.

## Shell conventions

- zsh and bash are both supported. Shell-independent setup lives in `.env/shell`, which `.zshrc` and `.bashrc` source after their own shell-specific parts (history, completion, plugins, key bindings); put new aliases/integrations there so the two stay in sync, and branch on `$ZSH_VERSION`/`$BASH_VERSION` only if unavoidable. Only `.zshrc` and `*.zsh` may use zsh-only syntax, only `.bashrc` bash-only. Everything else (`.env/*`) is sourced by both and must work in each: no `typeset -T/-U`, `${(P)var}`, glob qualifiers or `${!var}`; use `eval` for indirection. Keep `# shellcheck shell=bash`. Helpers in `.env/tools/core`: `path_append`/`path_prepend`, `dot_have` (executable lookup, ignores functions), `dot_unzip`, `dot_glibc_at_least`.
- `.env/tools/*` files follow one pattern: install the tool on first use if missing (brew on macOS, no-sudo download into `~/.local` on Linux), then configure it. Examples: `.env/tools/omp`, `.env/tools/yazi` (`y()` wrapper without cd-on-exit, auto-syncs plugins from `package.toml`), `.env/tools/nvim` (installs nvim + tree-sitter-cli, sets `EDITOR`), `.env/tools/core` (fzf, zoxide, uv, shared helpers).
- The base `PATH` is set once in `.env/tools/core` (`~/.local/bin` everywhere, homebrew dirs only on darwin). Use its `path_append`/`path_prepend` helpers for colon-separated vars (dedupes); they are not available yet in host profiles or `install.sh`.
- Python envs are uv-managed in `$ENVS_DIR` (default `~/software/envs`); `.env/env` creates one activation alias per folder. `$DEFAULT_ENV` names the env tools use (nvim's pyright); set both per host in a profile.
- Use `dot_have` (`.env/tools/core`; `whence -p` in zsh, `type -P` in bash) rather than `$commands`/`command -v` when checking for a tool installed mid-session (avoids a stale hash table).
- macOS quirks: `/bin/ls` ignores `LS_COLORS`, so `ls` is aliased to `gls`; `sed -i` needs an argument.

## Themes

**One source: the Ghostty palette** (16 ANSI slots plus text/background/cursor). Ghostty, herdr, oh-my-posh and Claude Code are tied to it by using only ANSI slots, so a palette change recolors all of them; give them new colors as slot names (`red`, `lightBlack`, ...), never hex. Programs that need hex (borders, sketchybar, the herdr wrapper) read the selected theme file via `theme --file terminal|herdr`.

**Selecting a theme: `theme`** (`.local/bin/theme`; without args it shows the current ones). Themes live in `.config/ghostty/themes/` (plus Ghostty's bundled ones). Ways to select:

- **Terminal** (Ghostty outside herdr): `theme NAME` writes the gitignored include `~/.config/ghostty/theme.ghostty`, which overrides the default `theme = Matrix Contrast` in `config.ghostty`; on macOS it then makes Ghostty reload its config (SIGUSR2). Matrix Contrast is a tweaked Matrix that repurposes slots so git diffs stay readable: 1 "red" = lime-yellow, 4 = dark green, 5 = spring green (herdr accent), 8 (zsh-autosuggestions) = muted grey-green; default text is teal. The slot comments in the file say what uses each slot.
- **From Rex**: `theme --sync` takes over the theme selected in Rex (pick one there, wait 10 s for Rex to save it, run it). `.local/bin/rex-theme` writes it to `.config/ghostty/themes/<name>`; in an existing file it replaces only changed colors, so the slot comments stay. My own themes are imported in Rex under the same names.
- **To Rex**: `theme NAME` (and so the sketchybar picker) also selects the theme of that name in Rex, or imports the file if Rex has none (`rex-theme --select`; needs Rex's Remote Control). Rex keeps its own copy: after editing a theme file, change the theme in Rex too, else `--sync` brings the old colors back.
- **Inside herdr**: `theme --herdr NAME|same` (alias `herdr-theme`; state `~/.config/ghostty/theme-herdr`, empty = `same` = the terminal theme). When it differs from the terminal theme, the `herdr` wrapper (`.env/tools/herdr`) sends its colors via OSC 4/10/11/12 just before attaching and resets them (OSC 104/110-112) on exit, so it applies on the next attach, from a shell that has the current wrapper.

What follows the palette:

- **herdr UI**: `[theme] name = "terminal"` in `.config/herdr/config.toml`; reload with `herdr server reload-config`. `~/.config/herdr/` is a real directory holding herdr's runtime state (sessions, sockets, logs); only the files inside it and my plugins (`plugins/<name>/`) are linked.
- **oh-my-posh**: one ANSI `[palette]` in `.config/ohmyposh/omp.toml` (no picker of its own), hues set to the closest Matrix Contrast slots. Because the slots were picked for Matrix Contrast's repurposed hues, standard palettes shift some meanings (dirty git red, errors gold).
  - Open a new shell to see config changes. Segments use purpose-named aliases (`p:git-foreground`, ...) that resolve to the palette's `hue-*` colors. ANSI names cannot be shaded (darken/lighten, gradients).
  - Nerd Font glyphs are invisible private-use chars, so string matching on them fails: edit with Python regex or write `\uXXXX`/`\U000XXXXX` in double-quoted TOML strings (single-quoted TOML strings are literal, `\n` needs double quotes).
  - `parentBackground`/`parentForeground` only resolve within the same `[[blocks]]`; separate blocks give the visible gap between groups. Powerline segments fade out on their own when last, so no extra "end" segment is needed.
  - Slow metrics (CPU/GPU) use the async cache pattern: `_omp_sysload` precmd hook in `.env/tools/omp` reads `~/.cache/ohmyposh/sysload` and refreshes it in a background job (`ps`/`ioreg` on macOS, `/proc/stat` deltas on Linux; GPU is macOS only), exposed as `OMP_CPU`/`OMP_GPU`. Bash and zsh compatible (zsh `precmd` / bash `PROMPT_COMMAND`); avoid zsh-only `&!`. Reuse it for any expensive prompt metric.
- **Claude Code**: theme `custom:ansi-contrast` (`~/.claude/themes/ansi-contrast.json`, not in this repo): `dark-ansi` with the prompt, sidebar and memory backgrounds moved from slot 8 (too bright behind text) to slot 0. `~/.claude/scripts/statusline.sh` uses ANSI colors unless a custom theme is selected; the earlier custom theme `~/.claude/themes/rose-pine.json` (`custom:rose-pine`) is kept.
- **sketchybar**: read `.config/sketchybar/README.md` before changing it (layouts, color roles, tools, limits).
- **Window borders**: `bordersrc` uses slots 5/7 of the herdr theme; `theme` reruns it.
- **Wallpaper** (macOS): when the terminal theme's colors change, `theme` runs `.local/bin/theme-wallpaper` in the background (about 2 s): `~/software/wallpapers/wallgen.py` draws new images into `~/Pictures/wallpapers/current` (added once in System Settings), `wallpaper --reload` shows them. macOS caches images by path, so changed images need new file names.
- **Yazi**: flavor `terminal` (`.config/yazi/flavors/terminal.yazi/`, ANSI names only; its header says which slots to avoid on slot 0), file names in the slots `ls` uses. Code previews: `tmtheme.xml` there writes slot n as `#<n in hex>000000` (alpha 0). File icons take the color of the file name (`Entity:icon` in `init.lua`), as yazi's own icon colors are hex. A running yazi follows a palette change by itself. The earlier Everforest flavor is kept. The floating window runs in kitty: `.raycast/scripts/yazi.sh` passes it the terminal theme's colors at launch.
- **Neovim**: colorscheme `ghostty` (`.config/nvim/colors/ghostty.lua`) puts the colors of the selected theme file (`theme --file`, read by `lua/config/ghostty.lua`) into everforest-nvim's highlight groups. A running Neovim picks up a changed theme when it regains focus. The fixed `everforest` stays available (`:colorscheme everforest`, or `preferred` in `lua/plugins/colorthemes.lua`) and is used on hosts without Ghostty's theme files.
- **slk**: theme `Terminal` (`.config/slk/themes/terminal.toml`, slot numbers only) with `transparent_background`, so panes have the terminal's background. A running slk follows a palette change by itself; after editing the theme file: `pkill -USR1 -x slk`. `Ctrl+y` in slk selects another theme and writes it to `config.toml`.
- **Shell output**: zsh-syntax-highlighting, zsh-autosuggestions (slot 8), `ls`/completion via `LS_COLORS`, git.

Config of the two:

- **Neovim** (LazyVim starter, `.config/nvim/`): options in `lua/config/options.lua`, autocmds in `lua/config/autocmds.lua`, plugins in `lua/plugins/`; versions pinned in `lazy-lock.json`. Derive custom highlight colors from the active colorscheme (`nvim_get_hl`, re-applied in a `ColorScheme` autocmd).
- **Yazi**: config in `.config/yazi/`; plugins pinned in `package.toml` (manage with `ya pkg add/upgrade`), not tracked in git; colors: see above.

## Working here

- Verify aliases, key bindings and startup in a pty: `script -q /dev/null zsh -ic '<cmds>' </dev/null` (or `bash -ic`); plain `zsh -ic` can hang (observed with eza and zoxide's `cd`). Strip colors with `sed 's/\x1b\[[0-9;]*m//g'`. Say what was not run (e.g. Linux install paths).
- Aliases are also defined in `.env/env` and `.env/hosts/*`, not only `.env/shell`: before adding one, `grep -rn 'alias NAME=' .env .zshrc .bashrc`.
- `.githooks/pre-commit` (enabled by `install.sh` via `core.hooksPath`) checks staged changes: gitleaks (regex fallback), `bash -n`/`zsh -n`, shellcheck (`.shellcheckrc`), `luac -p` for Lua, Python syntax, final newlines, sketchybar Lua pitfalls and offline checks (`.config/sketchybar/tools/offline.sh`), and that the rendered `.config/aerospace/aerospace.toml` has no edits besides the gaps (then re-renders it; `post-checkout`/`post-merge` re-render it too). Run it directly to check before committing.
- Keep README's contents table current when adding a tool or `.env/` file.
