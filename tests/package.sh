#!/usr/bin/bash
# Install and remove the real archive with pacman in a private user/mount
# namespace. Neither the host boot partition nor its pacman DB is writable.
set -euo pipefail
archive=$(realpath -- "${1:?pass a built .pkg.tar.zst}")
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
mkdir -p "$scratch"/{work,upper/{bin,share/{licenses,doc,libalpm/hooks},lib/initcpio/{install,hooks}}}
bwrap --unshare-all --die-with-parent --uid 0 --gid 0 --cap-add CAP_SYS_CHROOT \
  --dir /usr --overlay-src /usr --overlay "$scratch/upper" "$scratch/work" /usr \
  --symlink usr/bin /bin --symlink usr/bin /sbin --symlink usr/lib /lib --symlink usr/lib /lib64 \
  --tmpfs /etc --tmpfs /var --tmpfs /run --tmpfs /boot --tmpfs /tmp --tmpfs /sys \
  --dev /dev --proc /proc --ro-bind "$archive" /tmp/package.pkg.tar.zst --chdir / \
  --clearenv --setenv PATH /usr/bin --setenv HOME /tmp -- /usr/bin/bash -eu -o pipefail <<'SH'
mkdir -p /var/lib/pacman /var/log /var/cache/pacman/pkg /etc/pacman.d/hooks
printf '[options]\nArchitecture = auto\nSigLevel = Never\n' >/etc/pacman.conf
# Disable hooks inherited from the *host* (the namespace has no such kernel or
# Omarchy package installed). Hooks delivered by the new package remain active.
for path in /usr/share/libalpm/hooks/*.hook; do ln -s /dev/null "/etc/pacman.d/hooks/${path##*/}"; done
pkg=omarchy-native-boot-logo
pacman --noconfirm -Udd /tmp/package.pkg.tar.zst
pacman -Qk "$pkg"
[[ ! -e /etc/mkinitcpio.conf.d/zz-omarchy-native-boot-logo.conf ]]
[[ -z $(ls -A /boot) && -x /usr/bin/native-boot-logo-user ]]
! pacman -Qlq "$pkg" | grep -E '\.(bmp|png|efi|img)$' > /tmp/forbidden
test ! -s /tmp/forbidden
# If active state cannot be recovered on this deliberately unbootable system,
# pacman must refuse to remove the recovery executable and the installed hook.
mkdir -p /etc/mkinitcpio.conf.d
printf '# unrelated config, not ours\n' >/etc/mkinitcpio.conf.d/zz-omarchy-native-boot-logo.conf
if pacman --noconfirm -R "$pkg"; then echo 'pre-remove guard failed' >&2; exit 1; fi
pacman -Q "$pkg"; test -x /usr/bin/omarchy-native-boot-logo
rm /etc/mkinitcpio.conf.d/zz-omarchy-native-boot-logo.conf
pacman --noconfirm -R "$pkg"
[[ ! -e /usr/bin/omarchy-native-boot-logo && ! -e /usr/share/omarchy-native-boot-logo && -z $(ls -A /boot) ]]
printf 'PASS: install inert, no OEM/boot images shipped, unsafe removal blocked, clean removal.\n'
SH
