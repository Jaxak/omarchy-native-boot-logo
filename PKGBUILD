pkgname=omarchy-native-boot-logo
pkgver=0.1.0
pkgrel=2
pkgdesc='Keep the firmware logo on the Omarchy disk-unlock screen and desktop startup cover'
arch=('any')
options=('!debug')
license=('MIT')
depends=('omarchy' 'omarchy-settings' 'bash' 'python' 'mkinitcpio' 'patch' 'coreutils' 'systemd' 'libarchive' 'binutils' 'util-linux')
source=("$pkgname-$pkgver.tar")
sha256sums=('90cd4daceddc414447e232e05fe5b4086e875d0fd0c3af0f672a3c9718a8d76e')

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
  install -Dm644 AGENTS.md README.md CHANGELOG.md -t "$pkgdir/usr/share/doc/$pkgname"
  # Screenshots illustrate the repository README; do not ship OEM artwork.
  sed -i '\|^!\[.*\](docs/screenshots/|d' "$pkgdir/usr/share/doc/$pkgname/README.md"
  install -Dm644 LICENSE LICENSE.omarchy -t "$pkgdir/usr/share/licenses/$pkgname"
  ln -s -t "$pkgdir/usr/share/doc/$pkgname" "../../licenses/$pkgname/LICENSE" "../../licenses/$pkgname/LICENSE.omarchy"
}
