# MacBookPro13,2 Linux sleep fix

This was quite the project that took quite a few days to narrow down and pinpoint exactly where there issue stems from.
This fix is for folks that are experiencing long wait times for waking from sleep, sometimes mistaken as a system freeze and forcing a reboot, which is not the case most of the time. 
This fix also fixes the USB-C ports not working properly. I have yet to be able to unlock them for full Thunderbolt speed support, but for now they at least work in general.

Makes suspend/resume work properly on the **13-inch MacBook Pro (2016, four Thunderbolt 3 ports, Touch Bar)**, model identifier `MacBookPro13,2`, under Linux.

| | Before | After |
|---|---|---|
| Waking from sleep | Sometimes never wakes (s2idle); forced reboot | Wakes every time (deep / S3) |
| Black screen on wake | 5–35 s (up to 65 s with s2idle) | ~2 s |
| Wi-Fi after wake | Dead until reboot (with deep sleep) | Reconnects by itself |
| USB-C / Thunderbolt after wake | Works, but causes the long wait | Works, no wait |
| Keyboard backlight while asleep | Stays lit | Off; restored on wake |
| USB 3 on the USB-C ports | Never: everything falls back to USB 2 | 5 Gbps USB 3 |
| Touch Bar and Touch ID after wake ([t1bridge](https://github.com/standardagents/t1bridge)) | Touch Bar dark and Touch ID broken until a full shutdown | Both work after every wake |

Tested on Arch Linux ([Omarchy](https://omarchy.org)), kernels 7.2 and 7.3, systemd 262.

## What's wrong, and what this does

1. **s2idle sleep is unreliable.** The machine sometimes never comes back from it. This fix tells systemd to use deep (S3) sleep instead (`sleep.conf.d/50-macbookpro13-2-deep.conf`).

2. **The Broadcom BCM43602 Wi-Fi firmware dies across S3.** After resume every firmware command times out. The `brcmfmac` sleep hook unloads the driver before sleep and reloads it, in the background, after wake.

3. **The Thunderbolt 3 (Alpine Ridge) controllers stall resume.** While their PCI bridges (`8086:1578`) are attached, the kernel spends 5–35 s per bridge in `pci_pm_resume_noirq` ("Unable to change power state D3hot->D0, device inaccessible"), all on a black screen. The `thunderbolt-usb` hook removes the whole Thunderbolt PCI tree before sleep, so resume has nothing to wait for, then brings it back in the background after wake:
   - If the controllers kept their power (the usual case), a PCI rescan is enough.
   - If they lost it, the hook cold-starts each one through ACPI GPIOs (via `acpi_call`). Apple's own `PCED` power-on method alone leaves the link dead. The sequence: PERST# low, both power pins low for 3 s, power on, 0.5 s, release PERST#.

     | Root port | ACPI | Power GPIOs | PERST# GPIO |
     |---|---|---|---|
     | `00:1c.4` | `\_SB.PCI0.RP05` | `0x02060000`, `0x02060001` | `0x02060004` |
     | `00:1d.0` | `\_SB.PCI0.RP09` | `0x02060002`, `0x02060003` | `0x02060005` |

   It never power-cycles a controller that is still alive: doing that resets the PCI tree under the running kernel. "Alive" is judged by the root port's own PCIe link status (`DLActive+`), not by Apple's `UPSB.AVND`: with the bridge removed, that ACPI read can return the host bridge's ID (`0x19048086`) and make a dead controller look alive.

4. **USB-C ports only ever run at USB 2.** Every USB-C port has two paths: USB 2 wires to the chipset's USB controller, and the USB 3 lanes to the Alpine Ridge chip's own USB controller (`8086:15d4`). Linux runtime-suspends that controller when nothing uses it, and on these Macs it then never notices a device being plugged in, so the device only ever shows up on the USB 2 path. The udev rule `udev/90-macbookpro13-2-thunderbolt-usb3.rules` keeps both controllers awake. Measured cost on battery: about 0.02 W, within measurement noise. It also applies after every wake, because the sleep hook re-adds the controllers.

5. **The keyboard backlight stays on through sleep.** The SPI keyboard stays powered in S3 so it can wake the machine, and nothing turns its light off. The `kbd-backlight` sleep hook saves the brightness, switches the light off before sleep and restores it on wake.

6. **With t1bridge, the T1 chip (Touch Bar, Touch ID) breaks on every wake.** macOS tells the T1 when the Mac goes to sleep and wakes up, and so does the older `appleibridge` Touch Bar driver. [t1bridge](https://github.com/standardagents/t1bridge) does not. On wake the kernel resets a T1 that never heard the Mac leave: the Touch Bar stays dark, and the Secure Enclave rejects Touch ID ("authorize authentication credential failed") until a full shutdown. Restarting t1bridge's services or re-enumerating the T1 does not bring it back. The `t1-sleep` hook makes the same ACPI calls macOS and `appleibridge` make, through `acpi_call`:

   | When | ACPI call | What it does |
   |---|---|---|
   | Before sleep | `\_SB.PCI0.XHC1.RHUB.ASOC.SOCW 0` | EC mailbox command 1: Mac going to sleep |
   | After wake | `\_SB.PCI0.XHC1.RHUB.ASOC.SOCW 1` | EC mailbox commands 6, then 2: Mac awake |

   t1bridge's display driver also "parks" the panel before sleep (HID feature report 3 = `03 01 f4 01` on T1 interface 6) and never un-parks it, so the Touch Bar would come back dim. After wake the hook sends what macOS sends, `03 02 f4 01`, and reads the report back to check that it took.

   Before sleep it also stops `fprintd` and `t1-touchid-auth`, so a fingerprint scan the lock screen started as the lid closed doesn't stay open across the sleep. The hook does nothing unless t1bridge's `t1_cfgsel` module is loaded, so `appleibridge` users never get the calls twice. It logs to `/run/t1-sleep.log`, where both calls should end in `-> 0x0`.

## Install

Requirements: systemd, and the [`acpi_call`](https://github.com/nix-community/acpi_call) kernel module.

**Arch-based distros (recommended):** install it as a package. pacman then owns every file, so nothing can overwrite it silently, `pacman -Qkk macbookpro13-2-sleep-fix` verifies it, and `acpi_call` can't be removed from under it.

```sh
sudo pacman -S --needed base-devel acpi_call-dkms
git clone https://github.com/chrismonster13/macbookpro13-2-linux-sleep-fix
cd macbookpro13-2-linux-sleep-fix
makepkg -si
```

If you used `install.sh` before, add `--overwrite '/usr/lib/systemd/system-sleep/*' --overwrite '/etc/systemd/sleep.conf.d/*' --overwrite '/etc/udev/rules.d/90-macbookpro13-2-*'` when installing the built package with `sudo pacman -U`.

**Other distros:**

```sh
# Debian/Ubuntu: sudo apt install acpi-call-dkms
git clone https://github.com/chrismonster13/macbookpro13-2-linux-sleep-fix
cd macbookpro13-2-linux-sleep-fix
sudo ./install.sh
```

### Health check

Both install methods add `macbookpro13-2-sleep-fix-check`. It runs at every login and about 20 s after every wake. If an update or anything else breaks part of the fix (a missing hook, s2idle forced again, `acpi_call` not built for a new kernel, a Thunderbolt controller that didn't come back, USB 3 controllers allowed to idle), it shows a desktop notification listing what is wrong. Run it by hand to see every check:

```sh
macbookpro13-2-sleep-fix-check
```

The installer refuses to run on any model other than `MacBookPro13,2`, because the GPIO numbers are specific to this board. Other Alpine Ridge MacBooks (13,3 / 14,2 / 14,3) may well need the same treatment with different pins. Check your SSDTs before trying `--force`.

Check that it worked: `cat /sys/power/mem_sleep` should show `[deep]`. A USB 3 device on a USB-C port should show `5000` in `cat /sys/bus/usb/devices/*/speed`, not just `480`. After a wake, `journalctl -b | grep "controllers back"` should say `2 of 2`.

Uninstall: `sudo pacman -R macbookpro13-2-sleep-fix`, or `sudo ./uninstall.sh`.

## Troubleshooting

- **USB-C dead after a wake:** look at `/run/thunderbolt-sleep-rescan.log` (a trace of the last cold start) and open an issue with it. Running `sudo /usr/lib/systemd/system-sleep/thunderbolt-usb rescan` retries the cold start. A reboot always recovers.
- **Still a long black screen:** run `echo 1 | sudo tee /sys/power/pm_print_times`, suspend, wake, then look for large `after ... usecs` values in `journalctl -k -b`.
- **Touch Bar dead after wake:** this repo doesn't fix the Touch Bar. With the `apple-ib` / T1 drivers, mapping the driver's `.resume` to `.reset_resume` makes it survive both sleep modes.

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## Credits

Diagnosed and written by [Claude](https://claude.ai) (Anthropic), working hands-on with [@chrismonster13](https://github.com/chrismonster13), who did all the testing on real hardware.

## License

MIT. See [LICENSE](LICENSE).
