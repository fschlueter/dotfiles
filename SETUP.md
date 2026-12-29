# Setting up a new Mac

The steps `install.sh` cannot do: they need a login, a permission dialog, sudo or the old laptop. In order. What the script
does: [README.md](README.md#a-new-mac). **Not run on a fresh Mac yet**: fix it here when a step is wrong or missing.

## 1. On the old laptop

- [ ] `dotsync status` shows uncommitted and unpushed changes in `~/.dotfiles`, `~/.agents` and `~/.claude`: commit them, then `dotsync push`.
- [ ] `brew-drift` lists packages that are in no Brewfile: add what you still want.
- [ ] Copy what no repo holds:
  - secrets: `~/.ssh` (with `mfa.desy.de` for `totp`), `~/.openrouter-env`, the Keychain entries, a KeePass database (`.kdbx`, `.kdb`) if you still need one
  - `~/.atuin` (shell history), `~/.config/btop/btop.conf`, `~/Pictures/wallpapers`
  - own folders: `~/work`, `~/software` (without `envs`), `~/cowork`, `~/notes`; check the git checkouts for unpushed work

## 2. Base

- [ ] Command Line Tools (git, compilers): `xcode-select --install`
- [ ] [Homebrew](https://brew.sh) (asks for the password)
- [ ] `~/.ssh` in place, with a key that GitHub and Codeberg accept: `ssh -T git@github.com`
- [ ] `~/software/nuradio` and `~/software/rnog/daq/mattak` in place: the Python envs install them as editable packages

## 3. Everything the scripts do

```sh
git clone git@github.com:fschlueter/dotfiles.git ~/.dotfiles
~/.dotfiles/install.sh -n --agents --mac    # dry run: only prints
~/.dotfiles/install.sh --agents --mac       # or --mac=base: without the work packages, apps and Python envs
```

- [ ] It names what failed and what is missing; solve that and run the same command again. Some casks ask for the password.
- [ ] If stow reports a conflict, a real file is in the way: see README, Install.
- [ ] Log out and in once (keyboard, trackpad and appearance settings), open a new shell.

## 4. Apps

- [ ] App Store: Amphetamine, AusweisApp, uBlock Origin Lite, geteduroam; Pages, Numbers, Keynote if wanted
- [ ] By hand: oMLX (then load its models), Ivanti Secure Access (VPN)
- [ ] Start AeroSpace (it starts borders, and itself at login from then on), then `brew services start sketchybar`
- [ ] Permissions macOS asks for: Accessibility for AeroSpace, sketchybar, Raycast and Handy; Microphone for Handy; Automation (Amphetamine, System Events) and
  Location (Wi-Fi names) for sketchybar: [its README](.config/sketchybar/README.md), Requirements
- [ ] sudoers rule for sketchybar's energy mode switch: same place
- [ ] Rex: **Add Remote Host…** with `ssh://USER@HOST` for each server (`install.sh` installs the Rex server on Linux hosts)
- [ ] Raycast: log in or import the settings, add `~/.raycast/scripts` as a script directory
- [ ] Visual Studio Code: extensions and settings are not in this repo
- [ ] LaTeX, only if needed: `brew bundle --file ~/.dotfiles/brew/Brewfile.latex`

## 5. Herdr

- [ ] Start `herdr` (installs it on the first call), then in a pane, confirming each GitHub plugin:
  ```sh
  ~/.dotfiles/macos/setup.sh herdr
  herdr server reload-config
  ```
- [ ] Check: `ctrl+s` `w` opens the navigation box, and the sidebar shows the agent list of herdr-radar

## 6. Coding agents

- [ ] Install [Claude Code](https://code.claude.com/docs), run `claude` and log in
- [ ] Run `pi` and log in
- [ ] `~/.agents/install-links --check` and `policy-sync check` report no problems

## 7. Last check

- [ ] `dotsync status` is clean, `brew-drift` prints "no drift", and a new shell starts without errors
- [ ] Only if you work with `stationrc` again: `uv venv --python 3.13 ~/software/envs/pystationrc`, then
  `uv pip install --python ~/software/envs/pystationrc/bin/python -e ~/software/rnog/daq/stationrc`
