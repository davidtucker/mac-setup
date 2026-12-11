#!/bin/bash
# Lets every admin account on this Mac use Homebrew: install, upgrade and
# remove formulae and casks, and update the apps casks installed. Homebrew
# leaves each file writable only by the account that created it; this puts
# them all in the admin group, with group write.
#
#   scripts/share-homebrew.sh --all       every file, whoever owns it (sudo)
#   scripts/share-homebrew.sh             only the files you own (no password)
#   scripts/share-homebrew.sh --dry-run   count what would change
#
# Run it with --all once, from any admin account. After that, the brew
# function in home/.zshrc and `./setup.sh packages` run it without --all after
# each change, so what Homebrew adds stays shared. Without --all it does
# nothing until --all has run (until Homebrew's own folder is group-writable).

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

GROUP="admin"
ALL=0
while [ $# -gt 0 ]; do
  case "$1" in
    --all) ALL=1 ;;
    -n | --dry-run) DRY_RUN=1 ;;
    -h | --help) sed -n '2,14p' "$0" | sed -E 's/^# ?//'; exit 0 ;;
    *) die "Unknown option: $1" ;;
  esac
  shift
done

load_brew || die "Homebrew isn't installed."
case " $(id -Gn) " in
  *" $GROUP "*) ;;
  *) die "$USER isn't in the $GROUP group." ;;
esac

if [ "$ALL" != 1 ] && [ -z "$(find "$HOMEBREW_PREFIX" -maxdepth 0 -perm -g+w)" ]; then
  exit 0
fi

# find_files DIR TEST...: find the files in DIR that pass TEST, skipping
# symlinks (their own permissions are never checked). Only yours, unless --all.
find_files() {
  local dir="$1"
  shift
  if [ "$ALL" != 1 ]; then
    find "$dir" ! -type l -user "$USER" "$@"
  elif dry; then
    find "$dir" ! -type l "$@" 2>/dev/null
  else
    sudo find "$dir" ! -type l "$@"
  fi
}

# unshared DIR: how many of DIR's files aren't in $GROUP or group-writable.
unshared() {
  find_files "$1" \( ! -group "$GROUP" -o ! -perm -g+w \) -print 2>/dev/null | wc -l | tr -d ' '
}

# share DIR: put DIR's files in $GROUP and make them group-writable. macOS
# won't let anyone, even root, change an app bundle it protects unless the
# terminal has App Management permission; those are counted and skipped.
BLOCKED=0
share() {
  local dir="$1" n left
  n="$(unshared "$dir" || true)"
  [ "${n:-0}" -gt 0 ] || return 0
  if dry; then
    info "${C_DIM}[dry-run]${C_RESET} share $n files in $(pretty "$dir")"
    return 0
  fi
  find_files "$dir" ! -group "$GROUP" -exec chgrp "$GROUP" {} + 2>/dev/null || true
  find_files "$dir" ! -perm -g+w -exec chmod g+w {} + 2>/dev/null || true
  left="$(unshared "$dir" || true)"
  if [ "${left:-0}" -eq 0 ]; then
    ok "Shared $n files in $(pretty "$dir") with the $GROUP group"
  elif [ "$ALL" = 1 ]; then
    warn "$(pretty "$dir"): shared $((n - left)) files; macOS wouldn't let $left be changed"
    BLOCKED=1
  fi
}

# The apps that installed casks put in place: /Applications/NAME, or the
# cask's own target.
cask_apps() {
  HOMEBREW_NO_AUTO_UPDATE=1 brew info --cask --installed --json=v2 2>/dev/null |
    jq -r '.casks[].artifacts[] | objects | .app // empty | .[]
           | if type == "object" then .target // empty else . end'
}

if [ "$ALL" = 1 ]; then
  start_sudo_keepalive
fi

share "$HOMEBREW_PREFIX"

if ! apps="$(cask_apps)"; then
  warn "brew couldn't list the apps casks installed, so they weren't checked."
  dry && warn "From an account that doesn't own Homebrew, that works once its files are shared."
  exit 0
fi
# Apps a package installer put in place belong to root, and Homebrew updates
# them with sudo anyway, so they're left alone.
while IFS= read -r app; do
  [ -n "$app" ] || continue
  case "$app" in /*) ;; *) app="/Applications/$app" ;; esac
  if [ -d "$app" ] && [ "$(stat -f %Su "$app")" != root ]; then
    share "$app"
  fi
done <<<"$apps"

if [ "$BLOCKED" = 1 ]; then
  warn "macOS protects app bundles. Give the app you ran this from App Management"
  warn "permission (System Settings > Privacy & Security > App Management), quit"
  warn "and reopen it, then run this again."
  exit 1
fi
