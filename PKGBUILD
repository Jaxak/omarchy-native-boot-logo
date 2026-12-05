pkgname=omarchy-native-boot-logo
pkgver=0.1.0
pkgrel=1
pkgdesc='Keep the firmware logo on the Omarchy disk-unlock screen and desktop startup cover'
arch=('any')
options=('!debug')
license=('MIT' 'LicenseRef-Unspecified')
depends=('omarchy' 'omarchy-settings' 'bash' 'python' 'mkinitcpio' 'patch' 'coreutils' 'systemd' 'libarchive' 'binutils' 'util-linux')
source=("$pkgname-$pkgver.tar")
sha256sums=('a70a97f564b6b29a6883d3a916e5c4bab6f5afe4b9bdf6a2091ff10d553441be')

package() {
  cd "$srcdir/$pkgname-$pkgver"
  local data="$pkgdir/usr/share/$pkgname"
  install -Dm755 artwork/prepare -t "$data/artwork"
  install -m644 artwork/*.patch artwork/*.qml.in "$data/artwork/"
  install -Dm644 initcpio/install/$pkgname "$pkgdir/etc/initcpio/install/$pkgname"
  install -Dm644 initcpio/hooks/$pkgname "$pkgdir/etc/initcpio/hooks/$pkgname"
  install -Dm755 system/$pkgname session/native-boot-logo-user -t "$pkgdir/usr/bin"
  install -Dm644 system/*.hook -t "$pkgdir/usr/share/libalpm/hooks"
  install -Dm755 session/launch-shell -t "$data/session"
  install -m644 session/autostart.lua "$data/session/"
  install -Dm644 AGENTS.md Readme.md Changelog.md -t "$pkgdir/usr/share/doc/$pkgname"
  ln -s "../../licenses/$pkgname/LICENSE.omarchy" "$pkgdir/usr/share/doc/$pkgname/LICENSE.omarchy"
  install -Dm644 LICENSE.omarchy -t "$pkgdir/usr/share/licenses/$pkgname"
}
