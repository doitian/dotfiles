#!/usr/bin/env bash

set -e
set -u
[ -n "${DEBUG:-}" ] && set -x || true

# env PATH="/opt/homebrew/opt/rustup/bin:$PATH" brew bundle dump --force --file=Brewfile
brew bundle --file=Brewfile

# GUI apps inherit launchd's PATH, not the one set in ~/.zshenv
export GUI_PATH="$PATH"
if [[ ":$GUI_PATH:" != *":/opt/homebrew/bin:"* ]]; then
  echo "warning: /opt/homebrew/bin missing from PATH; run macos.sh from a login shell" >&2
fi
if ! sudo plutil -p /var/db/com.apple.xpc.launchd/config/*.plist 2>/dev/null | grep -qF -- "$GUI_PATH"; then
  echo "==> launchctl config user path (takes effect after reboot)"
  sudo launchctl config user path "$GUI_PATH"
fi
