#!/bin/bash
# Remove the MacBookPro13,2 sleep fix. Run as root: sudo ./uninstall.sh
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "error: run as root (sudo ./uninstall.sh)" >&2; exit 1; }

systemctl --global disable macbookpro13-2-sleep-fix-check.service >/dev/null 2>&1
rm -fv /usr/bin/macbookpro13-2-sleep-fix-check \
       /usr/lib/systemd/user/macbookpro13-2-sleep-fix-check.service \
       /usr/lib/systemd/system-sleep/brcmfmac \
       /usr/lib/systemd/system-sleep/thunderbolt-usb \
       /usr/lib/systemd/system-sleep/kbd-backlight \
       /usr/lib/systemd/system-sleep/t1-sleep \
       /etc/systemd/sleep.conf.d/50-macbookpro13-2-deep.conf \
       /etc/udev/rules.d/90-macbookpro13-2-thunderbolt-usb3.rules
udevadm control --reload
# /etc/modules-load.d/acpi_call.conf is left in place: other tools may use acpi_call.
echo "Removed. Sleep goes back to the kernel/systemd defaults on the next suspend."
