#!/usr/bin/env bash
# Install the wlan1 watchdog on a remote host (default: tesla-monitor).
#
# Usage:
#   ./install.sh              # install on tesla-monitor
#   ./install.sh other-host   # install on a different ssh host
#   ./install.sh --uninstall  # remove the watchdog from the remote host
set -euo pipefail

UNINSTALL=0
HOST=""
for arg in "$@"; do
    case "$arg" in
        --uninstall) UNINSTALL=1 ;;
        *) HOST="$arg" ;;
    esac
done
HOST="${HOST:-tesla-monitor}"

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [ "$UNINSTALL" -eq 1 ]; then
    echo "==> Uninstalling wlan1-watchdog from $HOST"
    ssh "$HOST" 'sudo systemctl disable --now wlan1-watchdog.timer 2>/dev/null || true
                 sudo rm -f /etc/systemd/system/wlan1-watchdog.service \
                           /etc/systemd/system/wlan1-watchdog.timer \
                           /usr/local/sbin/wlan1-watchdog.sh
                 sudo systemctl daemon-reload'
    echo "==> Done."
    exit 0
fi

echo "==> Installing wlan1-watchdog on $HOST"

# Stage files in a temp dir on the remote host
TMP=$(ssh "$HOST" 'mktemp -d')
trap 'ssh "$HOST" "rm -rf $TMP" >/dev/null 2>&1 || true' EXIT

scp -q "$DIR/wlan1-watchdog.sh" \
       "$DIR/wlan1-watchdog.service" \
       "$DIR/wlan1-watchdog.timer" \
       "$HOST:$TMP/"

ssh "$HOST" "
    set -eu
    sudo install -m 0755 '$TMP/wlan1-watchdog.sh'      /usr/local/sbin/wlan1-watchdog.sh
    sudo install -m 0644 '$TMP/wlan1-watchdog.service' /etc/systemd/system/wlan1-watchdog.service
    sudo install -m 0644 '$TMP/wlan1-watchdog.timer'   /etc/systemd/system/wlan1-watchdog.timer
    sudo systemctl daemon-reload
    sudo systemctl enable --now wlan1-watchdog.timer
"

echo "==> Running one check now (should be silent if wlan1 is healthy)..."
ssh "$HOST" 'sudo /usr/local/sbin/wlan1-watchdog.sh && echo "OK: wlan1 connected"'

echo "==> Timer status:"
ssh "$HOST" 'systemctl list-timers wlan1-watchdog.timer --no-pager'

echo
echo "==> Installed. Check logs with: ssh $HOST 'journalctl -t wlan1-watchdog'"