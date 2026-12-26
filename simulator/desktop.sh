#!/bin/bash
set -eu
channel=${CHANNEL_ZIP:-/app/channel.zip}
if [[ ! -r "$channel" || ! -f "$channel" ]]; then
    echo "Missing package: $channel" >&2
    exit 1
fi
Xvfb "$DISPLAY" -screen 0 1920x1080x24 -nolisten tcp -noreset &
for _ in {1..100}; do
    if xdpyinfo >/dev/null 2>&1; then break; fi
    sleep .1
done
xdpyinfo >/dev/null
openbox &
x11vnc -display "$DISPLAY" -localhost -forever -shared -nopw -rfbport 5900 -noxdamage &
websockify --web=/usr/share/novnc 6080 127.0.0.1:5900 &
# Electron runs inside a capability-free, unprivileged container. Only load trusted ZIPs.
roku-sim --no-sandbox --disable-gpu --mode=fhd --fullscreen -o "$channel" &
wait -n
exit 1
