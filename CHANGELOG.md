# Changelog

All notable changes to this project. Versions follow [semantic versioning](https://semver.org).

## [1.3.1] - 2026-12-11

### Fixed
- **The Touch Bar came back dim after every wake with t1bridge.** Before sleep, t1bridge's `appletbdrm` driver "parks" the panel (HID feature report 3 = `03 01 f4 01` on T1 interface 6), and nothing un-parks it on wake. The `t1-sleep` hook now sends the report macOS sends on wake (`03 02 f4 01`), as soon as the interface is back, and checks that it took. It runs as its own short systemd unit, so the wake doesn't wait for it. Found by [@padkiller-syno](https://github.com/padkiller-syno) on a MacBookPro13,3 ([t1bridge#68](https://github.com/standardagents/t1bridge/issues/68)).

### Changed
- Now depends on `python` (for the HID feature-report ioctls).

## [1.3.0] - 2026-12-11

### Added
- **Touch Bar and Touch ID now survive sleep with [t1bridge](https://github.com/standardagents/t1bridge).** t1bridge never tells the T1 that the Mac is going to sleep, so on every wake the Touch Bar stayed dark and Touch ID failed until a full shutdown. The new `t1-sleep` hook makes the ACPI calls macOS makes (`ASOC.SOCW 0` before sleep, `ASOC.SOCW 1` after wake) and stops any fingerprint scan in progress before sleep. It does nothing unless t1bridge is in use. Tested on 4 sleeps (lid and menu, 5 s to 17 min) on kernel 7.3.6, t1bridge 0.1.12.
- The health check also checks for the `t1-sleep` hook.

## [1.2.1] - 2026-12-06

### Fixed
- **A Thunderbolt controller that failed to come back once stayed dead until reboot.** If a controller didn't return after a wake and the Mac went back to sleep (for example, lid closed while a dock was connected), the `thunderbolt-usb` hook rewrote its list with only the controllers still present. The missing controller was dropped, so later wakes never cold-started it again ("1 of 1 controllers back"). The list now keeps every controller it has seen since boot.
- The pre-sleep step now waits for a cold start that is still running, so a quick re-suspend can't detach a controller halfway through its cold start.
- The controller link now gets 5 s per cold-start attempt (was 3 s).

### Changed
- `/run/thunderbolt-sleep-rescan.log` keeps the trace of every wake since boot, each with a timestamped header, instead of only the last one.

## [1.2.0] - 2026-12-06

### Fixed
- **USB-C ports on one side could stay dead after a wake.** When the firmware cut power to a Thunderbolt controller during sleep, the `thunderbolt-usb` hook could take the dead controller for a live one and skip its cold start. With the bridge removed, Apple's `UPSB.AVND` ACPI read returned the host bridge's ID (`0x19048086`) instead of `0xffffffff`. The hook still reported "2 of 2 controllers back". It now checks the root port's PCIe link status (`DLActive+`) instead, and counts the controllers Linux can actually see after the rescan.

### Added
- **Arch package** (`PKGBUILD`, install with `makepkg -si`). pacman owns every file, so an update can't overwrite one silently, `pacman -Qkk macbookpro13-2-sleep-fix` verifies them, and `acpi_call` is a required dependency.
- **Health check** `macbookpro13-2-sleep-fix-check`. A user service runs it at every login and about 20 s after every wake, and shows a desktop notification if anything is broken: a missing hook, s2idle forced again, `acpi_call` not loaded, a Thunderbolt controller missing, or the USB 3 controllers allowed to idle. Run it by hand to see every check.
- `install.sh` / `uninstall.sh` install and remove the health check too.

## [1.1.0] - 2026-12-06

### Added
- **USB 3 on the USB-C ports** (5 Gbps). Previously every device fell back to USB 2. Linux runtime-suspends the Alpine Ridge USB controllers (`8086:15d4`), and while suspended they never notice a device being plugged in. A udev rule keeps them awake. The measured battery cost is about 0.02 W, within measurement noise. The rule fires on `bind`, because the xHCI driver's probe re-enables runtime PM on this controller (`XHCI_DEFAULT_PM_RUNTIME_ALLOW`).
- **Keyboard backlight off during sleep.** The SPI keyboard stays powered in S3 and its light stayed on all through sleep. The `kbd-backlight` hook switches it off before sleep and restores the previous brightness on wake.

## [1.0.0] - 2026-12-06

### Added
- Deep (S3) sleep instead of s2idle, which sometimes never woke up.
- `brcmfmac` sleep hook: reloads the BCM43602 Wi-Fi driver around sleep, because its firmware dies across S3.
- `thunderbolt-usb` sleep hook: detaches the Thunderbolt 3 PCI tree before sleep, so resume no longer waits 5-35 s on a black screen. After wake it brings the tree back, cold-starting the controllers through ACPI GPIOs if they lost power.
- `install.sh` / `uninstall.sh`. The installer only runs on a `MacBookPro13,2`.

[1.3.1]: https://github.com/chrismonster13/macbookpro13-2-linux-sleep-fix/compare/v1.3.0...v1.3.1
[1.3.0]: https://github.com/chrismonster13/macbookpro13-2-linux-sleep-fix/compare/v1.2.1...v1.3.0
[1.2.1]: https://github.com/chrismonster13/macbookpro13-2-linux-sleep-fix/compare/v1.2.0...v1.2.1
[1.2.0]: https://github.com/chrismonster13/macbookpro13-2-linux-sleep-fix/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/chrismonster13/macbookpro13-2-linux-sleep-fix/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/chrismonster13/macbookpro13-2-linux-sleep-fix/releases/tag/v1.0.0
