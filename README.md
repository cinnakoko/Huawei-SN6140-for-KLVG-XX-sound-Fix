# Huawei SN6140 speaker/headphone switch

Fixes laptop speakers that keep playing when headphones are plugged in.

**Tested only on:** Huawei KLVG-XX (Conexant SN6140, subsystem `0x19e5329e`), CachyOS, kernel 7.4.

## Install

    sudo bash install.sh

Other boards are refused unless you pass `--force`. Use that at your own risk.

## Uninstall

    sudo bash install.sh uninstall

## How it works

A systemd service checks the headphone jack every second. When you plug or unplug,
it unmutes the `Speaker` control (which feeds both outputs on the tested board).
It turns the speaker amplifier (EAPD, node `0x17`) off with headphones in, and on without.
