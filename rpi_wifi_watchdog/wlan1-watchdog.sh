#!/usr/bin/env bash
# wlan1 watchdog: if wlan1 is not connected, force the Powerwall
# connection back up. Works around NetworkManager silently giving up
# on autoconnect after a failed activation storm (see 2026-12-01 outage).
set -u

IFACE=wlan1
PROFILE=Powerwall-WLAN1

state=$(nmcli -t -f DEVICE,STATE device 2>/dev/null | awk -F: -v i="$IFACE" '$1==i{print $2}')
[ "$state" = "connected" ] && exit 0

logger -t wlan1-watchdog "$IFACE state is '$state'; running nmcli connection up $PROFILE"
nmcli connection up "$PROFILE" >/dev/null 2>&1 \
    && logger -t wlan1-watchdog "reconnected" \
    || logger -t wlan1-watchdog "reconnect FAILED (will retry next run)"