#!/bin/bash
# Install the MacBookPro13,2 sleep fix. Run as root: sudo ./install.sh
set -euo pipefail
cd "$(dirname "$0")"

HOOKS=/usr/lib/systemd/system-sleep
CONF=/etc/systemd/sleep.conf.d

die() { echo "error: $*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "run as root (sudo ./install.sh)"

model=$(cat /sys/class/dmi/id/product_name 2>/dev/null || true)
if [[ $model != "MacBookPro13,2" && ${1:-} != "--force" ]]; then
  die "this fix is for the MacBookPro13,2 only (this machine: '${model:-unknown}').
The Thunderbolt hook drives GPIO pins that are specific to that board.
Pass --force only if you know your model uses the same ones."
fi

# The Thunderbolt hook needs acpi_call to cold-start the controllers.
if [[ ! -e /proc/acpi/call ]] && ! modprobe acpi_call 2>/dev/null; then
  die "the acpi_call kernel module is missing. Install it first:
  Arch:          pacman -S acpi_call-dkms   (or acpi_call for the stock kernel)
  Debian/Ubuntu: apt install acpi-call-dkms
  Fedora:        build from https://github.com/nix-community/acpi_call"
fi
if ! grep -rqs '^acpi_call' /etc/modules-load.d /usr/lib/modules-load.d; then
  echo acpi_call >/etc/modules-load.d/acpi_call.conf
  echo "added /etc/modules-load.d/acpi_call.conf (loads acpi_call at boot)"
fi

for f in brcmfmac thunderbolt-usb kbd-backlight t1-sleep; do
  if [[ -e $HOOKS/$f ]] && ! cmp -s "system-sleep/$f" "$HOOKS/$f"; then
    cp "$HOOKS/$f" "$HOOKS/.$f.bak-$(date +%Y%m%d%H%M%S)"
    echo "backed up existing $HOOKS/$f"
  fi
  install -Dm755 "system-sleep/$f" "$HOOKS/$f"
  echo "installed $HOOKS/$f"
done

install -Dm644 sleep.conf.d/50-macbookpro13-2-deep.conf "$CONF/50-macbookpro13-2-deep.conf"
echo "installed $CONF/50-macbookpro13-2-deep.conf"

install -Dm644 udev/90-macbookpro13-2-thunderbolt-usb3.rules /etc/udev/rules.d/90-macbookpro13-2-thunderbolt-usb3.rules
udevadm control --reload
udevadm trigger --action=bind --subsystem-match=pci --attr-match=vendor=0x8086 --attr-match=device=0x15d4
echo "installed /etc/udev/rules.d/90-macbookpro13-2-thunderbolt-usb3.rules (USB 3 on the USB-C ports)"

install -Dm755 macbookpro13-2-sleep-fix-check /usr/bin/macbookpro13-2-sleep-fix-check
install -Dm644 macbookpro13-2-sleep-fix-check.service /usr/lib/systemd/user/macbookpro13-2-sleep-fix-check.service
systemctl --global enable macbookpro13-2-sleep-fix-check.service >/dev/null 2>&1
echo "installed the health check (runs at login and after every wake; by hand: macbookpro13-2-sleep-fix-check)"

# Warn about anything that still forces s2idle.
# (systemd only reads *.conf in the drop-in folder)
if grep -qsE '^\s*MemorySleepMode\s*=\s*s2idle' /etc/systemd/sleep.conf /etc/systemd/sleep.conf.d/*.conf \
   || grep -q 'mem_sleep_default=s2idle' /proc/cmdline; then
  echo "warning: something still forces s2idle (a sleep.conf file or mem_sleep_default=s2idle"
  echo "         on the kernel command line). Remove it or deep sleep won't be used."
fi

echo
echo "Done. Next suspend uses deep sleep. Check with: cat /sys/power/mem_sleep  ([deep] should be selected)"
