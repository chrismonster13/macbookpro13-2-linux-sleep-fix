# Build and install from a clone of this repo:  makepkg -si
pkgname=macbookpro13-2-sleep-fix
pkgver=1.3.1
pkgrel=1
pkgdesc="MacBookPro13,2: reliable deep sleep, fast wake, Wi-Fi/Thunderbolt/USB 3 after wake, keyboard light off in sleep, Touch Bar and Touch ID after wake with t1bridge"
arch=('any')
url="https://github.com/chrismonster13/macbookpro13-2-linux-sleep-fix"
license=('MIT')
depends=('systemd' 'acpi_call' 'pciutils' 'libnotify' 'glib2' 'python')
install=$pkgname.install
backup=('etc/systemd/sleep.conf.d/50-macbookpro13-2-deep.conf'
        'etc/udev/rules.d/90-macbookpro13-2-thunderbolt-usb3.rules')

package() {
  cd "$startdir"
  for hook in brcmfmac thunderbolt-usb kbd-backlight t1-sleep; do
    install -Dm755 "system-sleep/$hook" "$pkgdir/usr/lib/systemd/system-sleep/$hook"
  done
  install -Dm644 sleep.conf.d/50-macbookpro13-2-deep.conf "$pkgdir/etc/systemd/sleep.conf.d/50-macbookpro13-2-deep.conf"
  install -Dm644 udev/90-macbookpro13-2-thunderbolt-usb3.rules "$pkgdir/etc/udev/rules.d/90-macbookpro13-2-thunderbolt-usb3.rules"
  install -Dm755 macbookpro13-2-sleep-fix-check "$pkgdir/usr/bin/macbookpro13-2-sleep-fix-check"
  install -Dm644 macbookpro13-2-sleep-fix-check.service "$pkgdir/usr/lib/systemd/user/macbookpro13-2-sleep-fix-check.service"
  install -Dm644 LICENSE "$pkgdir/usr/share/licenses/$pkgname/LICENSE"
}
