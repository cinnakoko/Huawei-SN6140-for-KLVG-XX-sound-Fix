#!/bin/bash
# Speaker/headphone switch for Huawei laptops with the Conexant SN6140 codec.
# Tested on: Huawei KLVG-XX (subsystem 0x19e5329e), CachyOS, kernel 7.4.
# Usage: sudo bash install.sh [--force | uninstall]
set -euo pipefail

NAME=speaker-jack-switch
SCRIPT=/usr/local/bin/$NAME.sh
UNIT=/etc/systemd/system/$NAME.service
TESTED_ID=0x19e5329e

[ "$EUID" -eq 0 ] || { echo "Please run with sudo."; exit 1; }

if [ "${1:-}" = "uninstall" ]; then
    systemctl disable --now "$NAME" 2>/dev/null || true
    rm -f "$SCRIPT" "$UNIT"
    systemctl daemon-reload
    echo "Removed. Reboot to reset the sound chip."
    exit 0
fi

codec=$(grep -l SN6140 /proc/asound/card*/codec#0 2>/dev/null | head -n1 || true)
[ -n "$codec" ] || { echo "No SN6140 codec found. This fix is not for your machine."; exit 1; }

id=$(awk '/^Subsystem Id:/ {print $3}' "$codec")
if [ "$id" != "$TESTED_ID" ] && [ "${1:-}" != "--force" ]; then
    echo "Untested board: $id (tested: $TESTED_ID)."
    echo "Run 'sudo bash install.sh --force' to try anyway."
    exit 1
fi

if ! command -v hda-verb >/dev/null || ! command -v amixer >/dev/null; then
    if command -v pacman >/dev/null; then
        pacman -S --needed alsa-tools alsa-utils
    else
        echo "Install alsa-tools and alsa-utils, then run this again."
        exit 1
    fi
fi

cat > "$SCRIPT" <<'EOF'
#!/bin/bash
card=$(grep -l SN6140 /proc/asound/card*/codec#0 | head -n1 | sed 's/.*card\([0-9]*\).*/\1/')
[ -n "$card" ] || exit 1
last=""

while true; do
    if amixer -c "$card" cget iface=CARD,name='Headphone Jack' | grep -q 'values=on'; then
        jack=in; amp=0x00
    else
        jack=out; amp=0x02
    fi

    # only on plug/unplug, so it doesn't undo your mute button
    if [ "$jack" != "$last" ]; then
        sleep 1
        amixer -q -c "$card" sset Speaker unmute
        last=$jack
    fi

    hda-verb "/dev/snd/hwC${card}D0" 0x17 SET_EAPD_BTLENABLE "$amp" >/dev/null 2>&1
    sleep 1
done
EOF
chmod 755 "$SCRIPT"

cat > "$UNIT" <<EOF
[Unit]
Description=Switch speakers and headphones on jack changes
StartLimitIntervalSec=0

[Service]
ExecStart=$SCRIPT
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable "$NAME"
systemctl restart "$NAME"
echo "Installed. Plug and unplug your headphones to test."
