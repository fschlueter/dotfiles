#!/usr/bin/env bash
# Install GNU Stow (macOS: Homebrew, Linux: from source into ~/.local) and symlink this repo into $HOME.
# On Linux also installs zsh and the Rex server into ~/.local if missing.
# Usage: ./install.sh [--agents] [--mac[=base]] [stow args], e.g. `./install.sh -n -v` for a dry run (changes nothing).
#   --agents    also clone the private agent config repos (see AGENT_REPOS; needs SSH access)
#               and run ~/.agents/install-links
#   --mac=base  macOS: also install brew/Brewfile.base and run macos/setup.sh without the Python parts
#   --mac       macOS: the same with Brewfile.work and Brewfile.apps, and all of macos/setup.sh
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

AGENT_REPOS=(
    "$HOME/.claude ssh://git@codeberg.org/fschlueter/claude-config.git"
    "$HOME/.agents ssh://git@codeberg.org/fschlueter/agents.git"
)

agents=0
mac=""
dry=0
stow_args=()
for a in "$@"; do
    case "$a" in
        --agents) agents=1 ;;
        --mac) mac=full ;;
        --mac=base) mac=base ;;
        --mac=*) echo "install.sh: unknown $a (--mac or --mac=base)" >&2; exit 2 ;;
        *)
            # stow's dry run, also in combined short options (-nv)
            if [[ "$a" == --no || "$a" == --simulate || "$a" =~ ^-[a-zA-Z]*n[a-zA-Z]*$ ]]; then dry=1; fi
            stow_args+=("$a") ;;
    esac
done
if [[ -n "$mac" && "$OSTYPE" != darwin* ]]; then echo "install.sh: --mac is for macOS only" >&2; exit 2; fi

# Runs a command; in a dry run only prints it
run() {
    if ((dry)); then echo "+ $*"; else "$@"; fi
}

# Fail early with the full list of missing tools (no sudo here, so they can't be installed for you)
require() {
    local missing=() c
    for c in "$@"; do
        command -v "$c" >/dev/null || missing+=("$c")
    done
    if ((${#missing[@]})); then
        echo "Missing required tools: ${missing[*]}. Install them first (e.g. ask an admin / apt)." >&2
        exit 1
    fi
}

install_stow() {
    if [[ "$OSTYPE" == darwin* ]]; then
        command -v brew >/dev/null || { echo "Homebrew missing, see https://brew.sh" >&2; exit 1; }
        brew install stow
    else
        # Stow is plain Perl: fill in the few build-time placeholders by hand instead of
        # ./configure && make, so only perl is needed (no make, no sudo).
        require curl tar perl
        local tmp lib ver
        tmp="$(mktemp -d)"
        lib="$HOME/.local/share/stow/lib"
        curl -fsSL https://ftp.gnu.org/gnu/stow/stow-latest.tar.gz | tar xz -C "$tmp" --strip-components=1
        ver="$(sed -n "s/^AC_INIT(\[stow\],[[:space:]]*\[\([^]]*\)\].*/\1/p" "$tmp/configure.ac")"
        mkdir -p "$lib/Stow" "$HOME/.local/bin"
        sed "s/@VERSION@/$ver/" "$tmp/lib/Stow.pm.in" > "$lib/Stow.pm"
        sed "s/@VERSION@/$ver/" "$tmp/lib/Stow/Util.pm.in" > "$lib/Stow/Util.pm"
        sed -e "s|^#!@PERL@|#!/usr/bin/env perl|" -e "s/@VERSION@/$ver/" \
            -e "s|^@USE_LIB_PMDIR@|use lib \"$lib\";|" "$tmp/bin/stow.in" > "$HOME/.local/bin/stow"
        chmod 755 "$HOME/.local/bin/stow"
        rm -rf "$tmp"
    fi
}

# zsh is the shell these dotfiles are written for. Without root, install a static build
# (romkatv/zsh-bin, x86_64 and aarch64) into ~/.local.
install_zsh() {
    require curl tar
    curl -fsSL https://raw.githubusercontent.com/romkatv/zsh-bin/master/install \
        | sh -s -- -q -d "$HOME/.local" -e no
}

# Server for the Rex terminal on the laptop, which looks for `rex` in ~/.local/bin when it connects over ssh.
# Official installer without root; with systemd it also sets up a user service that starts at boot.
install_rex() {
    require curl
    curl -fsSL --connect-timeout 10 https://pkgs.superlogical.com/rex/install.sh | sh -s -- --user
}

# Clone repo $2 into $1. An existing non-git $1 is kept (it may hold runtime state such as
# logins and sessions); only the paths the repo tracks are moved into $1.backup-<date>.
# Activates a repo's tracked .githooks/ dir, if it has one (git never does this on clone).
use_repo_hooks() {
    if [[ -d "$1/.githooks" ]]; then git -C "$1" config core.hooksPath .githooks; fi
}

install_agent_repo() {
    local dest="$1" url="$2" tmp backup f
    if [[ -e "$dest/.git" ]]; then
        if [[ "$(git -C "$dest" remote get-url origin 2>/dev/null)" == "$url" ]]; then
            echo "agents: $dest already cloned"
            use_repo_hooks "$dest"
        else
            echo "agents: $dest is another git repo, skipped" >&2
        fi
        return
    fi

    tmp="$(mktemp -d "$dest.clone.XXXXXX")"
    git clone --quiet --no-checkout "$url" "$tmp/repo" || { rm -rf "$tmp"; return 1; }
    mkdir -p "$dest"

    # .git moves into $dest last: until then a re-run after an interruption starts over
    backup="$dest.backup-$(date +%Y%m%d-%H%M%S)"
    while IFS= read -r f; do
        if [[ -e "$dest/$f" || -L "$dest/$f" ]]; then
            mkdir -p "$backup/$(dirname "$f")"
            mv "$dest/$f" "$backup/$f"
        fi
    done < <(git -C "$tmp/repo" ls-tree -r --name-only HEAD)
    git --git-dir="$tmp/repo/.git" --work-tree="$dest" reset --quiet --hard HEAD
    mv "$tmp/repo/.git" "$dest/.git"
    rm -rf "$tmp"

    use_repo_hooks "$dest"
    echo "agents: cloned $url into $dest"
    [[ -d "$backup" ]] && echo "agents: replaced files moved to $backup"
    return 0
}

# So a previous ~/.local install is found (and the fresh one is usable below)
export PATH="$HOME/.local/bin:$PATH"
# A new shell on a fresh Mac does not have Homebrew on PATH yet
if [[ "$OSTYPE" == darwin* && -x /opt/homebrew/bin/brew ]] && ! command -v brew >/dev/null; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
fi
require git
command -v stow >/dev/null || run install_stow

if [[ "$OSTYPE" != darwin* ]]; then
    command -v zsh >/dev/null || run install_zsh
fi

run git -C "$DOTFILES" submodule update --init --recursive
run git -C "$DOTFILES" config core.hooksPath .githooks

# Stow "folds" missing dirs into a single symlink. Pre-create ~/.config so only its
# subfolders get linked, otherwise other apps would write their configs into this repo.
# Same for folders whose apps keep runtime state next to the linked config.
run mkdir -p "$HOME/.config/worktrunk" "$HOME/.config/herdr/plugins/config/hhdebb.herdr-radar" "$HOME/.local/bin"

# Host profile: files to leave unlinked on this host (e.g. macOS-only configs on Linux)
if ((dry)); then DOTFILES_DRY_RUN=1; fi  # hosts/darwin: no python3 link
# shellcheck disable=SC1091
DOTFILES_ENV_DIR="$DOTFILES/.env" . "$DOTFILES/.env/host"
ignore=()
for r in $DOTFILES_STOW_IGNORE; do ignore+=(--ignore="$r"); done

echo "dotfiles: installing profile '$DOTFILES_PROFILE'"
cd "$DOTFILES"
if command -v stow >/dev/null; then
    stow --restow --target="$HOME" ${ignore[@]+"${ignore[@]}"} ${stow_args[@]+"${stow_args[@]}"} .
else
    echo "+ stow --restow --target=$HOME ."  # dry run, stow not installed yet
fi

# AeroSpace reads the gitignored aerospace.toml, rendered from aerospace.toml.in (sketchybar/layout.sh re-renders it)
if [[ "$OSTYPE" == darwin* && ! -f .config/aerospace/aerospace.toml ]]; then
    run .config/aerospace/render.sh
fi

# After the host profile, so that a host can opt out with DOTFILES_AUTO_INSTALL=0. Not fatal.
if [[ "$OSTYPE" != darwin* && "${DOTFILES_AUTO_INSTALL-1}" != 0 ]] && ! command -v rex >/dev/null; then
    run install_rex || echo "install.sh: Rex server install failed, see above; the rest goes on" >&2
fi

if ((agents)); then
    for r in "${AGENT_REPOS[@]}"; do
        # shellcheck disable=SC2086  # "dest url" pair
        run install_agent_repo $r
    done
    # Link Claude Code config, skills, scripts and pi configs into ~/.claude and ~/.pi (conflicts are reported, not fatal)
    if [[ -x "$HOME/.agents/install-links" ]]; then
        run "$HOME/.agents/install-links" || echo "agents: install-links reported conflicts, see above" >&2
    fi
fi

# Homebrew packages, then what brew and stow do not cover. --no-upgrade: only add what is missing.
# A failed package (e.g. a cask whose app is already there) does not stop the rest; it is reported at the end.
if [[ -n "$mac" ]]; then
    failed=()
    files=(base)
    steps=(fonts sbarlua launchd defaults hidekey yazi herdr)
    if [[ "$mac" == full ]]; then
        files=(base work apps)
        steps+=(tools envs)
    fi
    command -v brew >/dev/null || { echo "Homebrew missing, see https://brew.sh" >&2; exit 1; }
    for b in "${files[@]}"; do
        run brew bundle install --no-upgrade --file "$DOTFILES/brew/Brewfile.$b" || failed+=("brew/Brewfile.$b")
    done
    if ((dry)); then steps=(-n "${steps[@]}"); fi
    "$DOTFILES/macos/setup.sh" "${steps[@]}" || failed+=(macos/setup.sh)
    if ((${#failed[@]})); then
        echo "install.sh: problems in ${failed[*]}, see above; run the same command again once they are solved" >&2
        exit 1
    fi
    echo "install.sh: done; the steps left for you are in SETUP.md"
fi

# Run the shell-start auto-installs (.env/tools/*: fzf, zoxide, uv, atuin, nvim, yazi, ...) once now,
# so they don't all happen in the first new shell.
run zsh -ic true || echo "dotfiles: shell-start installs reported errors, see above" >&2
echo "dotfiles: done; run 'exec zsh' to load the new config in this shell"
