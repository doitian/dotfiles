#!/usr/bin/env bash

set -e
set -u
[ -n "${DEBUG:-}" ] && set -x || true

install=1
for arg in "$@"; do
  case "$arg" in
  --no-install) install=0 ;;
  *)
    echo "usage: $0 [--no-install]" >&2
    exit 1
    ;;
  esac
done

# env PATH="/opt/homebrew/opt/rustup/bin:$PATH" brew bundle dump --force --file=Brewfile
if [ "$install" = 1 ]; then
  brew bundle --file=Brewfile
fi

# GUI apps inherit launchd's PATH, not the one set in ~/.zshenv
export GUI_PATH="$PATH"
if [[ ":$GUI_PATH:" != *":/opt/homebrew/bin:"* ]]; then
  echo "warning: /opt/homebrew/bin missing from PATH; run macos.sh from a login shell" >&2
fi
if ! sudo plutil -p /var/db/com.apple.xpc.launchd/config/*.plist 2>/dev/null | grep -qF -- "$GUI_PATH"; then
  echo "==> launchctl config user path (takes effect after reboot)"
  sudo launchctl config user path "$GUI_PATH"
fi

# GUI apps get SSH_AUTH_SOCK from launchd, which points at Apple's ssh-agent by default
if gpgconf_bin="$(command -v gpgconf)"; then
  ssh_sock_label="local.gpg-agent-ssh-sock"
  ssh_sock_plist="$HOME/Library/LaunchAgents/$ssh_sock_label.plist"
  mkdir -p "$(dirname "$ssh_sock_plist")"
  cat >"$ssh_sock_plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$ssh_sock_label</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/sh</string>
    <string>-c</string>
    <string>$gpgconf_bin --launch gpg-agent; /bin/launchctl setenv SSH_AUTH_SOCK "\$($gpgconf_bin --list-dirs agent-ssh-socket)"</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
</dict>
</plist>
EOF
  echo "==> launchctl bootstrap $ssh_sock_label"
  launchctl bootout "gui/$(id -u)/$ssh_sock_label" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$ssh_sock_plist"
fi
