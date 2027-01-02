# dotfiles

Personal shell and app configuration for macOS and Linux, symlinked into `$HOME` with [GNU Stow](https://www.gnu.org/software/stow/).

## Load order

An interactive shell runs, top to bottom. Every file shown is always sourced, except in `.env/hosts/`: the OS default plus at most one host profile.

```
~/.zshrc  or  ~/.bashrc       (a bash login shell gets there via the stock ~/.profile or ~/.bash_profile;
│                              non-interactive bash, e.g. scp, stops at the top of .bashrc)
├── zsh:  history, nonomatch, compinit + .zsh/plugins/zsh-completions, zsh-autosuggestions,
│         key bindings, shwordsplit
│   bash: history, system bash_completion (first one found), readline bindings
├── .env/host                 always: picks the profile (reads ~/.config/dotfiles/host, `hostname -f`),
│   │                         exports DOTFILES_* flags, prints the banner. install.sh sources it too.
│   ├── .env/hosts/darwin  OR  .env/hosts/linux     always: the OS default
│   └── .env/hosts/<name>     at most one, only if it exists, on top: $DOTFILES_HOST > ~/.config/dotfiles/host > FQDN
├── .env/shell                aliases (ls/ll/la/lt/grep), TERM fallback for xterm-ghostty
│   ├── .env/tools/core       path_append/path_prepend, dot_have, dot_unzip, dot_glibc_at_least;
│   │                         base PATH; installs fzf, zoxide, uv if missing
│   ├── (shell)               LS_COLORS, fzf init + FZF_DEFAULT_COMMAND, zoxide (as cd), uv completion (bash)
│   ├── .env/tools/omp        installs oh-my-posh if missing; CPU/GPU hook; oh-my-posh init
│   ├── .env/tools/yazi       defines y() (installs yazi and its plugins on first call; no cd on exit)
│   ├── .env/tools/nvim       EDITOR/VISUAL; defines nvim() (installs nvim and tree-sitter on first call)
│   ├── (shell)               alias vim
│   ├── .env/tools/eza        installs eza if missing; ls-style ls, ll, la, lt, ltree, lsize become eza
│   ├── .env/tools/herdr      defines herdr() (installs herdr on first call); cached zsh/bash completion
│   ├── .env/tools/reviewr    defines reviewr() (installs it on first call)
│   ├── .env/tools/wt         worktrunk shell integration (wt(), installs wt on first call), wth
│   ├── .env/tools/pyright    defines pyright() (installs it on first call; uses the $DEFAULT_ENV interpreter)
│   └── .env/env              SOFTWARE, venv aliases from ENVS_DIR, DEFAULT_ENV, PYTHONPATH, MATPLOTLIBRC, npm cooldown, RNO-G paths,
│                             thisroot (macOS), uv, git and vd aliases
└── zsh: completion menu + list-colors (needs LS_COLORS), then zsh-syntax-highlighting (wraps all widgets defined before it),
          zsh-history-substring-search (after it, as its README asks) + Up/Down bindings
```

The shell-specific part must come first: bash's `history -a` has to be in `PROMPT_COMMAND` before `.env/tools/omp` puts the prompt hook ahead of it (bash < 5.1), bash-completion and zsh's `compinit` before fzf/zoxide, and `shwordsplit` before the bash-style shared files. Profiles run before `.env/shell`, so they can preset variables (`SOFTWARE`, `ENVS_DIR`, `python_module_extra`, ...) that `.env/env` only defaults.

## Platforms and hosts

The building blocks (shell setup, `.env/*` tool installers, nvim, yazi, prompt themes) are written to work on both macOS and Linux, with OS checks (`$OSTYPE`) where behaviour differs. Anything outside `.zshrc`/`*.zsh` stays bash-compatible.

Hosts differ through a **profile** (`.env/hosts/<profile>`), not through branches. `.env/host` picks the first that exists of: `$DOTFILES_HOST`, the first line of `~/.config/dotfiles/host` (untracked override), the FQDN (`hostname -f`; short names collide, e.g. two hosts called `rno-g`); otherwise the OS default (`darwin` or `linux`). A profile is a small bash-compatible script that sets:

| Variable | Effect |
|----------|--------|
| `DOTFILES_STOW_IGNORE` | space-separated regexes `install.sh` passes to stow as `--ignore` (e.g. the macOS-only configs on Linux) |
| `DOTFILES_AUTO_INSTALL` | `0` stops missing fzf/zoxide/uv/oh-my-posh/eza/atuin being installed at shell start, and the Rex server by `install.sh` (default `1`) |
| `DOTFILES_NVIM_AI` | AI nvim plugins to load (`claudecode`, `minuet`); the others stay unloaded, their pins stay in `lazy-lock.json` |
| `DOTFILES_TMUX_PLUGINS` | folder for tmux's TPM plugins; must be exported (default `~/scratch/tmux/plugins`) |
| `ENVS_DIR` | folder holding the Python envs; `.env/env` creates one activation alias per env (default `$SOFTWARE/envs`) |
| `DEFAULT_ENV` | env in `ENVS_DIR` that tools use, e.g. pyright (nvim and the `pyright` wrapper) (default `py314`; `hosts/darwin` sets `py315`, the Python Homebrew ROOT is built for) |

It can also hold aliases and exports for that host (the laptop's DESY aliases live in `hosts/darwin`). To give a server its own settings, add `.env/hosts/<FQDN>` and re-run `./install.sh`.

### Linux distributions

The installers download prebuilt binaries, so what runs depends on the glibc of the host:

| Distribution | glibc | nvim (needs 2.34) | tree-sitter-cli (needs 2.39) |
|--------------|-------|:-----------------:|:----------------------------:|
| AlmaLinux / RHEL / Rocky 8 | 2.28 | no | no |
| AlmaLinux / RHEL / Rocky 9 | 2.34 | yes | needs `cargo` |
| AlmaLinux / RHEL / Rocky 10 | 2.39 | yes | yes |
| Debian 11 / Ubuntu 20.04 | 2.31 | no | no |
| Debian 12 / Ubuntu 22.04 | 2.35-2.36 | yes | needs `cargo` |
| Debian 13 / Ubuntu 24.04 | 2.39-2.41 | yes | yes |

- Without a usable nvim the `nvim` wrapper prints a message; install Neovim >= 0.11 yourself.
- Without tree-sitter-cli nvim still works, but nvim-treesitter cannot build parsers. The wrapper installs it with `cargo` if present, otherwise it remembers the failure in `~/.cache/no-tree-sitter` (delete it to retry). nvim-treesitter also needs a C compiler (`cc`).
- yazi uses static musl builds and has no glibc requirement.
- glibc minimums were read from the released binaries; the install paths have not yet been run on real servers.

## Contents

| Path | What |
|------|------|
| `.zshrc`, `.bashrc` | per-shell parts only: history, completion, plugins, key bindings. Login shells must source `.bashrc`; the stock `~/.profile` (Debian/Ubuntu) and `~/.bash_profile` (RHEL/Alma) already do, so no `.bash_profile` is shipped |
| `.env/shell` | everything shell-independent, sourced by both: aliases, PATH, colors, fzf, zoxide, prompt, tools, environments |
| `.zsh/plugins/` | zsh plugins as git submodules (completions, autosuggestions, syntax highlighting, history substring search: type a prefix, then Up/Down) |
| `.env/env` | coding and software environment, sourced by `.env/shell` |
| `.env/tools/core` | base PATH, installs fzf, zoxide and uv on first use; shared helpers (`path_append`/`path_prepend`, `dot_have`, `dot_unzip`, `dot_glibc_at_least`) |
| `.env/tools/eza` | installs [eza](https://eza.rocks) on first use; `ls` (grid), `ll`/`la` (long, git status), `lt` (newest last), `ltree`, `lsize` use eza; GNU `ls` aliases without it |
| `.env/tools/omp` | [oh-my-posh](https://ohmyposh.dev) prompt setup |
| `.env/tools/yazi` | `y` wrapper for the [yazi](https://yazi-rs.github.io) file manager (cd's into its last dir), installs yazi and its plugins on first use |
| `.env/tools/nvim` | `nvim` wrapper, installs [Neovim](https://neovim.io) and `tree-sitter-cli` on first use |
| `.env/tools/herdr` | `herdr` wrapper, installs [herdr](https://herdr.dev) on first use (official installer); shell completion; key binding cheat sheet; recolors Ghostty with another theme while herdr is attached (`theme --herdr`, alias `herdr-theme`); `herdr-plugins-sync` installs the GitHub plugins missing on this host and registers my own from `.config/herdr/plugins/` (remote servers need their own) |
| `.env/tools/reviewr` | [reviewr](https://github.com/persiyanov/herdr-reviewr): diff review with line comments for the agent, without herdr; installed on first use (release binary into `~/.local/bin`, version and checksum fixed in the file), opened by `cmd+r` in Rex |
| `.env/tools/wt` | [worktrunk](https://worktrunk.dev) (`wt`, git worktrees), installed on first use (macOS: Homebrew, Linux: release binary into `~/.local/bin`); its shell integration (cd after `wt switch`, completion); `wth <branch>` = `wt switch` + open the worktree in its own herdr workspace |
| `.env/tools/atuin` | [atuin](https://atuin.sh) shell history (SQLite, Ctrl+R search replaces fzf's; Up/Down unchanged), installed at shell start with the official installer into `~/.atuin/bin`; config and data in `~/.atuin` |
| `.env/tools/pyright` | `pyright` wrapper, installs the [pyright](https://github.com/microsoft/pyright) CLI on first use (`uv tool`); passes `--pythonpath $ENVS_DIR/$DEFAULT_ENV/bin/python` unless a project config or `--pythonpath` is given |
| `.env/host`, `.env/hosts/` | host profiles (see above) |
| `.hushlogin` | silences `login`'s "Last login" line and motd; macOS only (`hosts/linux` skips it, so servers still show admin notices) |
| `.config/git/` | git user config (`config`: identity, diff context lines drawn faint) and global ignore (`ignore`); a host's `~/.gitconfig`, if present, overrides `config` |
| `.config/ghostty/` | [Ghostty](https://ghostty.org) terminal config |
| `.config/kitty/` | [kitty](https://sw.kovidgoyal.net/kitty/) config, used for the floating yazi window (macOS) |
| `.config/rex/` | [Rex](https://www.superlogical.com/rex) terminal key bindings (`init.lua`); reload with `rex config reload` |
| `.config/slk/` | [slk](https://github.com/gammons/slk) (Slack in the terminal): `config.toml` (slk writes its own changes, e.g. pane widths, into it) and `themes/terminal.toml` (ANSI slots, so it follows the `theme` selection); logins are in `~/.local/share/slk` |
| `.config/ohmyposh/` | oh-my-posh config (`omp.toml`; ANSI colors, so it follows the `theme` selection) |
| `.config/herdr/` | [herdr](https://herdr.dev) config (`config.toml`) and my own plugins (`plugins/sticky-nav`: navigation keys without the prefix until Esc; `plugins/tab-count`: tab count in the sidebar; `plugins/herdr-radar`: agent sidebar, [my fork](#herdr-radar) as a submodule); `~/.config/herdr/` also holds herdr runtime state, so only the files and plugin folders are linked (`install.sh` pre-creates the folders) |
| `.config/worktrunk/` | worktrunk user config: worktrees in `~/cowork/<repo>/<branch>`, NuRadioMC hooks (antenna-model symlink, C++ ray tracer build); `~/.config/worktrunk/` also holds approvals, so only the file is linked |
| `.local/bin/dotsync` | `dotsync [push\|pull\|status]`: pushes or pulls `~/.dotfiles`, `~/.agents`, `~/.claude` (default `$DOTFILES_SYNC`: push on the laptop, pull elsewhere); after pulling changes it re-runs `install.sh` or `~/.agents/install-links` |
| `.local/bin/brew-drift` | compares the installed packages with `brew/` and `macos/uv-tools.txt`, see [A new Mac](#a-new-mac) (macOS) |
| `.local/bin/totp` | `totp ssh HOST`: answers DESY's OTP prompt (secret in `~/.ssh/mfa.desy.de`, needs `oathtool` and `expect`) |
| `.local/bin/theme` | `theme [NAME]`, `theme --sync` (the theme selected in Rex), `theme --herdr NAME\|same`: selects the theme for Ghostty and Rex and for herdr panes; borders and sketchybar follow it, and on macOS the wallpaper |
| `.local/bin/rex-theme` | `rex-theme DIR`: writes the theme selected in Rex as a Ghostty theme file; `rex-theme --select FILE`: selects a theme file's theme in Rex; used by `theme` (macOS) |
| `.local/bin/theme-wallpaper` | draws wallpapers in the theme's colors into `~/Pictures/wallpapers/current`, run by `theme`; needs `~/software/wallpapers` and the `py314` env (macOS) |
| `.local/bin/wallpaper` | `wallpaper [[--reload] FOLDER]` (macOS): shows or sets the image folder the desktop wallpaper cycles (folder added once in System Settings; rewrites WallpaperAgent's undocumented `Index.plist`) |
| `.local/bin/wt-workspace` | opens (or refocuses) a worktree: in Rex as a tab of the project's session, in herdr in its own workspace; used by `wth` and as `wt switch -x wt-workspace` (`wt-herdr`: old name) |
| `.local/bin/wt-workspace-close` | closes the tab or workspace of a removed worktree; worktrunk's post-remove hook (`wt-herdr-close`: old name) |
| `.config/yazi/` | yazi config; plugins are pinned in `package.toml` (manage with `ya pkg add/upgrade`) and not tracked in git |
| `.tmux.conf` | tmux: passes image escape codes and `TERM`/`TERM_PROGRAM` through, so yazi image previews work inside tmux; Ctrl+S as a second prefix next to Ctrl+B; plugins via TPM in `$DOTFILES_TMUX_PLUGINS` (vim-tmux-navigator, tmux-power), cloned on first start |
| `.config/nvim/` | [LazyVim](https://www.lazyvim.org) config (from the starter); plugins are installed by lazy.nvim on first start, pinned in `lazy-lock.json` |
| `.config/aerospace/` | [AeroSpace](https://github.com/nikitabobko/AeroSpace) window manager config (macOS, see its [README](.config/aerospace/README.md)) |
| `.config/sketchybar/` | [SketchyBar](https://github.com/FelixKratz/SketchyBar) Lua config (SbarLua) with two layouts: horizontal at the top (`items/`) and vertical on the left (`items_left/`); `sbl [top\|left\|toggle]` (`layout.sh`) or right-clicking the Apple item switches them and sets AeroSpace's gaps (bar on the main display only); colors follow the `theme` selection (macOS) |
| `.config/borders/` | [JankyBorders](https://github.com/FelixKratz/JankyBorders) window borders, started by AeroSpace; `bordersrc` colors them like herdr's pane borders (slots 5/7 of the herdr theme, reapplied by `theme`), no focused border on floating, accordion, fullscreen or lone windows (AeroSpace reruns it on focus/layout change); `borders-reload` reapplies it (macOS) |
| `.raycast/scripts/` | [Raycast](https://www.raycast.com) script commands: `yazi` (floating kitty window), `rnog` (copies a Keychain password, clears the clipboard after 30 s) (macOS) |

## Install

A new personal laptop: [A new Mac](#a-new-mac) and, for the steps left to do by hand, [SETUP.md](SETUP.md).

```sh
git clone <repo-url> ~/.dotfiles
~/.dotfiles/install.sh
```

[`install.sh`](install.sh) does the following and is safe to re-run:

1. Needs `git` up front. Installs stow if it is missing: via Homebrew on macOS, on Linux into `~/.local` (no sudo; needs `curl`, `tar` and `perl`, no `make`).
2. On Linux, installs a static zsh into `~/.local` if zsh is missing.
3. Initialises the plugin submodules and enables the pre-commit hook (`.githooks/pre-commit`: secret scan with gitleaks or a regex fallback, `bash -n`/`zsh -n`, shellcheck if installed).
4. Creates `~/.config` if missing, so stow links its subfolders instead of the whole directory.
5. Runs `stow --restow --target=$HOME .`, i.e. links every file in this repo to the same path under `$HOME`.
6. On Linux, installs the server for the [Rex](https://www.superlogical.com/rex) terminal if `rex` is missing: official installer, `~/.local/bin/rex`, no sudo; with systemd also a user service that starts at boot. Needs glibc 2.26 or Alpine 3.21. It does not update itself: `curl -fsSL https://pkgs.superlogical.com/rex/install.sh | sh -s -- --user`, then `rex server stop` and `rex server start`. On a Mac, Rex comes with `--mac` and brings its own server.

Extra arguments are passed to stow. `./install.sh -n -v` is a dry run: stow simulates, all other steps are only printed.

Optional: `./install.sh --agents` also clones my private agent configs (needs SSH access; listed in `AGENT_REPOS`): `~/.agents` (shared skills, scripts, Claude Code and pi config) and `~/.claude` (only Claude Code's `settings.json`). An existing directory is kept, since it may hold logins and sessions; only the files the repo tracks are moved to `<dir>.backup-<date>`. A directory that already is a clone is left alone. Afterwards it runs `~/.agents/install-links`, which symlinks the Claude Code config (CLAUDE.md, hooks, mods, themes), skills, scripts and pi configs into `~/.claude` and `~/.pi/agent`.

If a real file already exists at a link location (e.g. `~/.zshrc` or `~/.bashrc` on a fresh machine), stow aborts with a conflict. Move the file away, or run `./install.sh --adopt` to move it into the repo, then check `git diff`.

### A new Mac

`./install.sh --mac` also installs the Homebrew packages and sets up what neither Homebrew nor stow covers; `--mac=base` does so without the work packages, the apps and the Python parts. Both only add what is missing and never upgrade or remove anything.

| File | What |
|------|------|
| `brew/Brewfile.base` | what the configs here need, and everyday tools (with `--mac=base` and `--mac`) |
| `brew/Brewfile.work`, `brew/Brewfile.apps` | physics and development, apps (only with `--mac`) |
| `brew/Brewfile.latex` | optional; no option installs it |
| `brew/dropped.txt` | left out on purpose; `brew-drift` does not report these |
| `macos/setup.sh` | steps `fonts`, `sbarlua`, `launchd`, `defaults`, `hidekey`, `yazi`, `herdr`, `tools` and `envs`; run single ones with `macos/setup.sh STEP`, `-n` only prints |
| `macos/launchd/`, `macos/envs/`, `macos/uv-tools.txt` | LaunchAgents, package lists of the Python envs, uv tools |

`brew-drift` compares the laptop with these lists. After installing something worth keeping, add it to a Brewfile.

### herdr-radar

`.config/herdr/plugins/herdr-radar` is a submodule with my fork [fschlueter/herdr-radar](https://github.com/fschlueter/herdr-radar), branch `hide-old`. Every host clones it over https; `herdr-plugins-sync` registers it where Node.js 18 or newer is installed. On the laptop, `macos/setup.sh herdr` makes it a checkout to work in (SSH push URL, remote `upstream`, updates merge instead of detaching).

To take in upstream changes (merge, not rebase: older commits of this repo point at the fork's commits):

```sh
cd ~/.dotfiles/.config/herdr/plugins/herdr-radar
git fetch upstream && git merge upstream/main
git push origin hide-old
herdr plugin action invoke hhdebb.herdr-radar.state-restart
```

Then commit the new pointer (`.config/herdr/plugins/herdr-radar`) in this repo. `dotsync push` refuses while the fork lacks the commit it points to.

## How stow is used here

The repo root is a single stow package whose layout mirrors `$HOME`. To add a config, put it at its home-relative path in the repo and re-run `./install.sh`. Stow links whole directories where it can, so new files in e.g. `~/.config/ghostty/` land in the repo directly.

Files that should not be linked (git files, `.DS_Store`, this README, `install.sh`, `.githooks/`, `.shellcheckrc`, `brew/`, `macos/`) are listed in [`.stow-local-ignore`](.stow-local-ignore).

To remove all links: `cd ~/.dotfiles && stow -D --target=$HOME .`
