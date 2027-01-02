#!/usr/bin/env bash
# Sets up what Homebrew and stow do not cover on a Mac. Run by install.sh --mac; safe to re-run: what is there is kept.
# Usage: macos/setup.sh [-n] [STEP ...]   (-n: only print the commands; default: all steps, in this order)
#   fonts     sketchybar-app-font (pinned) and the agent logos of herdr-radar, into ~/Library/Fonts
#   sbarlua   SbarLua (sketchybar's Lua module), built from a pinned commit into ~/.local/share/sketchybar_lua
#   launchd   my LaunchAgents: key remapping
#   defaults  macOS settings: Dock, Finder, keyboard, trackpad, appearance (some need a new login); Rex settings
#   hidekey   Cmd+H off in all installed apps, for vim motions in Rex; run again after installing an app
#   yazi      yazi's plugins, and my own one, fit.yazi (private repo: needs the GitHub SSH key)
#   herdr     herdr plugins (asks before each GitHub one) and agent integrations, git setup of the herdr-radar submodule
#   tools     uv tools (uv-tools.txt)
#   envs      Python envs in ~/software/envs (envs/*.txt); needs brew/Brewfile.work and my NuRadioMC and mattak checkouts
# Runs with macOS's own bash 3.2.
set -euo pipefail

[[ "$OSTYPE" == darwin* ]] || { echo "macos/setup.sh: macOS only" >&2; exit 1; }
MACOS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES="${MACOS%/*}"
BREW_PREFIX="${HOMEBREW_PREFIX:-/opt/homebrew}"
export PATH="$HOME/.local/bin:$BREW_PREFIX/bin:$PATH"

APP_FONT_VERSION=3.0.20  # must match .config/sketchybar/helpers/app_icons.lua
APP_FONT_SHA=eee36e18f8d650d5677ed18a74bd97a94c3c075fa2073603a9187f8482400d77
SBARLUA_COMMIT=dba9cc421b868c918d5c23c408544a28aadf2f2f
ALL_STEPS="fonts sbarlua launchd defaults hidekey yazi herdr tools envs"

dry=0
steps=()
for a in "$@"; do
    case "$a" in
        -n) dry=1 ;;
        -h | --help) sed -n '2,13p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *)
            [[ " $ALL_STEPS " == *" $a "* ]] || { echo "setup.sh: unknown step $a (steps: $ALL_STEPS)" >&2; exit 2; }
            steps+=("$a") ;;
    esac
done
# shellcheck disable=SC2206  # word splitting intended
((${#steps[@]})) || steps=($ALL_STEPS)

# Runs a command; with -n only prints it
run() {
    if ((dry)); then printf '+'; printf ' %q' "$@"; echo; else "$@"; fi
}
ok() { echo "ok: $*"; }
todo() { echo "todo: $*" >&2; }  # something is missing: says what to do, the other steps go on

step_fonts() {
    local dir="$HOME/Library/Fonts" f tmp src
    f="$dir/sketchybar-app-font.ttf"
    if [[ -f $f && "$(sha "$f")" == "$APP_FONT_SHA" ]]; then
        ok "sketchybar-app-font $APP_FONT_VERSION"
    else
        tmp="$(mktemp "${TMPDIR:-/tmp}/app-font.XXXXXX")"
        run curl -fsSL -o "$tmp" \
            "https://github.com/kvndrsslr/sketchybar-app-font/releases/download/v$APP_FONT_VERSION/sketchybar-app-font.ttf"
        if ((!dry)) && [[ "$(sha "$tmp")" != "$APP_FONT_SHA" ]]; then
            rm -f "$tmp"
            echo "sketchybar-app-font: wrong checksum, not installed" >&2
            return 1
        fi
        run mkdir -p "$dir"
        run install -m 644 "$tmp" "$f"
        rm -f "$tmp"
    fi

    # Same file name as the plugin's own font install (its lib/font.js), so it finds this one
    src="$DOTFILES/.config/herdr/plugins/herdr-radar/dist/HerdrAgentIconsMax-Regular.ttf"
    if [[ ! -f $src ]]; then
        todo "herdr-radar is not checked out: git -C ~/.dotfiles submodule update --init, then macos/setup.sh fonts"
        return
    fi
    f="$(sha "$src")"
    f="$dir/HerdrAgentIconsMax-${f:0:8}.ttf"
    if [[ -f $f ]]; then ok "agent icons font"; else run mkdir -p "$dir"; run install -m 644 "$src" "$f"; fi
}
sha() { shasum -a 256 "$1" | cut -d' ' -f1; }

step_sbarlua() {
    local tmp dest="$HOME/.local/share/sketchybar_lua/sketchybar.so"
    if [[ -f $dest ]]; then ok "SbarLua"; return; fi
    tmp="$(mktemp -d "${TMPDIR:-/tmp}/sbarlua.XXXXXX")"
    run git init --quiet "$tmp"
    run git -C "$tmp" fetch --quiet --depth 1 https://github.com/FelixKratz/SbarLua "$SBARLUA_COMMIT"
    run git -C "$tmp" checkout --quiet FETCH_HEAD
    run make -C "$tmp" install
    rm -rf "$tmp"
}

step_launchd() {
    local src label dest dir="$HOME/Library/LaunchAgents"
    run mkdir -p "$dir"
    for src in "$MACOS"/launchd/*.plist; do
        label="$(basename "$src" .plist)"
        dest="$dir/$label.plist"
        if [[ -e $dest || -L $dest ]]; then
            ok "$label (kept as it is)"
            continue
        fi
        run ln -s "$src" "$dest"
        run launchctl bootstrap "gui/$UID" "$dest" || todo "$label did not load now; it does at the next login"
    done
}

# Only settings that differ from macOS's own; read from the old laptop
step_defaults() {
    local d t
    # Dock: left, hidden, small, no magnification
    run defaults write com.apple.dock orientation -string left
    run defaults write com.apple.dock autohide -bool true
    run defaults write com.apple.dock tilesize -int 16
    run defaults write com.apple.dock magnification -bool false
    run defaults write com.apple.dock mineffect -string scale
    run defaults write com.apple.dock minimize-to-application -bool true
    run defaults write com.apple.dock expose-group-apps -bool true
    run defaults write com.apple.dock showAppExposeGestureEnabled -bool false
    # Hot corners: top left off, bottom left Mission Control, bottom right Quick Note
    run defaults write com.apple.dock wvous-tl-corner -int 1
    run defaults write com.apple.dock wvous-bl-corner -int 2
    run defaults write com.apple.dock wvous-br-corner -int 14
    for t in tl bl br; do run defaults write com.apple.dock "wvous-$t-modifier" -int 0; done

    # Finder: path bar, list view, new windows show the home folder, search the last used scope, empty old trash
    run defaults write com.apple.finder ShowPathbar -bool true
    run defaults write com.apple.finder FXPreferredViewStyle -string Nlsv
    run defaults write com.apple.finder FXDefaultSearchScope -string SCev
    run defaults write com.apple.finder NewWindowTarget -string PfHm
    run defaults write com.apple.finder NewWindowTargetPath -string "file://$HOME/"
    run defaults write com.apple.finder FXRemoveOldTrashItems -bool true

    # Mouse and trackpad: tap to click, no natural scrolling, fast tracking
    for d in com.apple.AppleMultitouchTrackpad com.apple.driver.AppleBluetoothMultitouch.trackpad; do
        run defaults write "$d" Clicking -bool true
    done
    run defaults -currentHost write NSGlobalDomain com.apple.mouse.tapBehavior -int 1
    run defaults write NSGlobalDomain com.apple.swipescrolldirection -bool false
    run defaults write NSGlobalDomain com.apple.mouse.scaling -float 3
    run defaults write NSGlobalDomain com.apple.trackpad.scaling -float 3

    # Appearance and windows: dark, orange accent, double click on the title bar maximizes, tiles without margins
    run defaults write NSGlobalDomain AppleInterfaceStyle -string Dark
    run defaults write NSGlobalDomain AppleAccentColor -int 1
    run defaults write NSGlobalDomain AppleHighlightColor -string "1.000000 0.874510 0.701961 Orange"
    run defaults write NSGlobalDomain AppleActionOnDoubleClick -string Maximize
    run defaults write com.apple.WindowManager EnableTiledWindowMargins -bool false

    # Rex, until init.lua can set these: the names are undocumented (Rex 1.0.2). The theme comes from `theme`, which
    # needs remoteControl, as does .config/aerospace/rex-window.sh
    run defaults write com.superlogical.rex Workspace.tabStyle -string vertical
    run defaults write com.superlogical.rex Workspace.sidebarPosition -string left
    run defaults write com.superlogical.rex Workspace.terminalCursorStyle -string underline
    run defaults write com.superlogical.rex Workspace.cursorShadersEnabled -bool true
    run defaults write com.superlogical.rex Workspace.cursorShader -string blazeNoTrail
    run defaults write com.superlogical.rex Workspace.terminalCopyOnSelect -bool true
    run defaults write com.superlogical.rex Workspace.showsActivePaneBorder -bool true
    run defaults write com.superlogical.rex Workspace.lastTabCloseBehavior -string closeSession
    run defaults write com.superlogical.rex Workspace.appIcon -string shell
    run defaults write com.superlogical.rex Workspace.appIconVisibility -string dockOnly
    run defaults write com.superlogical.rex rex.client.remoteControl -bool true
    if pgrep -xq Rex; then todo "Rex is running: quit it and run macos/setup.sh defaults again, or it may keep its old settings"; fi

    # Shortcuts off: Spotlight's Cmd+Space (64) and Cmd+Option+Space (65), for Raycast; Ctrl+Space (60: previous input
    # source, 163), for completion in nvim
    run defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add \
        64 '<dict><key>enabled</key><false/><key>value</key><dict><key>parameters</key><array><integer>32</integer><integer>49</integer><integer>1048576</integer></array><key>type</key><string>standard</string></dict></dict>' \
        65 '<dict><key>enabled</key><false/><key>value</key><dict><key>parameters</key><array><integer>32</integer><integer>49</integer><integer>1572864</integer></array><key>type</key><string>standard</string></dict></dict>' \
        60 '<dict><key>enabled</key><false/><key>value</key><dict><key>parameters</key><array><integer>32</integer><integer>49</integer><integer>262144</integer></array><key>type</key><string>standard</string></dict></dict>' \
        163 '<dict><key>enabled</key><false/><key>value</key><dict><key>parameters</key><array><integer>32</integer><integer>49</integer><integer>262144</integer></array><key>type</key><string>standard</string></dict></dict>'

    run killall Dock Finder || true
    echo "defaults: log out and in once for the keyboard, trackpad and appearance settings"
}

# macOS has no switch for Cmd+H: its menu item ("Hide <app>", so one entry per app) moves to Ctrl+Opt+Cmd+H.
# In the global domain, as macOS protects the preferences of sandboxed apps like Safari and Mail.
step_hidekey() {
    local app name n=0 args=()
    for app in /Applications/*.app /Applications/Utilities/*.app "$HOME/Applications"/*.app \
        /System/Applications/*.app /System/Applications/Utilities/*.app /System/Library/CoreServices/Finder.app \
        /System/Library/CoreServices/Applications/*.app /System/Cryptexes/App/System/Applications/Safari.app; do
        if [[ ! -f $app/Contents/Info.plist ]]; then continue; fi
        n=$((n + 1))
        name="$(basename "$app" .app)"
        args+=("Hide $name" "@~^h")
        # the menu usually shows the bundle name, which can differ from the file name
        app="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleName' "$app/Contents/Info.plist" 2>/dev/null || true)"
        if [[ -n $app && $app != "$name" ]]; then args+=("Hide $app" "@~^h"); fi
    done
    run defaults write NSGlobalDomain NSUserKeyEquivalents -dict-add "${args[@]}"
    echo "hidekey: $n apps; restart running apps to apply it"
}

step_yazi() {
    local src="$HOME/software/fit.yazi" plugins="$HOME/.config/yazi/plugins"
    # .env/tools/yazi installs the pinned plugins only while the plugins folder is missing or older than package.toml,
    # so they have to come before the link below
    if [[ -d $plugins/git.yazi ]]; then
        ok "yazi plugins"
    elif command -v ya >/dev/null; then
        run ya pkg install
    else
        todo "yazi is missing: brew install yazi, then macos/setup.sh yazi"
        return
    fi
    if [[ ! -d $src ]]; then
        run mkdir -p "${src%/*}"
        if ! run git clone --quiet git@github.com:fschlueter/fit.yazi.git "$src"; then
            todo "fit.yazi (image previews in yazi): add the GitHub SSH key, then macos/setup.sh yazi"
            return
        fi
    fi
    if [[ -e $plugins/fit.yazi ]]; then
        ok "fit.yazi"
    else
        run mkdir -p "$plugins"
        run ln -s "$src" "$plugins/fit.yazi"
    fi
}

step_herdr() {
    local radar="$DOTFILES/.config/herdr/plugins/herdr-radar" key=submodule..config/herdr/plugins/herdr-radar status name
    # My fork as a working checkout: a plain "git submodule update" would leave local commits on no branch
    if [[ -e $radar/.git ]]; then
        run git -C "$DOTFILES" config "$key.update" merge
        run git -C "$radar" remote set-url --push origin git@github.com:fschlueter/herdr-radar.git
        git -C "$radar" remote get-url upstream >/dev/null 2>&1 \
            || run git -C "$radar" remote add upstream https://github.com/hhdebb/herdr-radar
        if ! git -C "$radar" show-ref --verify --quiet refs/heads/hide-old; then
            run git -C "$radar" checkout --quiet -b hide-old
            run git -C "$radar" branch --quiet --set-upstream-to origin/hide-old
        fi
    fi

    if ! command -v herdr >/dev/null || ! herdr plugin list >/dev/null 2>&1; then
        todo "start herdr once (it installs itself), then in a pane: ~/.dotfiles/macos/setup.sh herdr"
        return
    fi
    if ((dry)); then
        echo "+ herdr-plugins-sync"
    else
        # shellcheck disable=SC2016  # expanded by the inner bash
        DOTFILES_AUTO_INSTALL=0 _sh=bash bash -c '. "$1/.env/tools/core" && . "$1/.env/tools/herdr" && herdr-plugins-sync' \
            _ "$DOTFILES"
    fi
    status="$(herdr integration status 2>/dev/null)"
    for name in claude pi; do
        if [[ $status == *"$name: current"* ]]; then ok "herdr integration $name"; else run herdr integration install "$name"; fi
    done
}

step_tools() {
    local req py dir
    dir="${UV_TOOL_DIR:-$HOME/.local/share/uv/tools}"
    while read -r req py; do
        case "$req" in '' | '#'*) continue ;; esac
        if [[ -d $dir/${req%%\[*} ]]; then ok "uv tool $req"; continue; fi
        run uv tool install ${py:+--python "$py"} "$req" </dev/null || todo "uv tool $req failed"
    done <"$MACOS/uv-tools.txt"
}

step_envs() {
    make_env py315 3.15
    make_env py314 3.14
    make_env pytest_nuradio 3.14
}

# Usage: make_env NAME PYTHON. Homebrew's Python, as Homebrew's ROOT only works with that one.
make_env() {
    local dir="${ENVS_DIR:-$HOME/software/envs}/$1" py="$BREW_PREFIX/opt/python@$2/bin/python$2" src complete=1
    # .incomplete: an earlier run failed or was stopped before all packages were in; continue there
    if [[ -d $dir && ! -e $dir/.incomplete ]]; then ok "env $1"; return; fi
    if [[ ! -x $py ]]; then todo "env $1 needs python@$2: brew bundle --file ~/.dotfiles/brew/Brewfile.work"; return; fi
    if [[ ! -d $dir ]]; then
        run uv venv --python "$py" "$dir"
        run touch "$dir/.incomplete"
    fi
    if ! run uv pip install --python "$dir/bin/python" -r "$MACOS/envs/$1.txt"; then
        todo "env $1 is incomplete: run macos/setup.sh envs again"
        return 1
    fi
    # Editable; --no-deps: the versions come from the list above
    for src in "$HOME/software/nuradio" "$HOME/software/rnog/daq/mattak"; do
        if [[ -d $src ]]; then
            run uv pip install --python "$dir/bin/python" --no-deps -e "$src" \
                || { complete=0; todo "env $1: installing $src failed; run macos/setup.sh envs again"; }
        else
            todo "env $1: $src is missing; later: uv pip install --python $dir/bin/python --no-deps -e $src"
        fi
    done
    if ((complete)); then run rm -f "$dir/.incomplete"; fi
}

failed=()
for s in "${steps[@]}"; do
    echo "== $s"
    # A subshell with its own set -e, so that one failing step does not stop the others
    set +e
    (set -e; "step_$s")
    ret=$?
    set -e
    ((ret == 0)) || failed+=("$s")
done
if ((${#failed[@]})); then
    echo "setup.sh: failed: ${failed[*]}; run again with: ~/.dotfiles/macos/setup.sh ${failed[*]}" >&2
    exit 1
fi
