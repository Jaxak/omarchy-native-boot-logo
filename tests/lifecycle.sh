#!/usr/bin/bash
# A tiny real PE/CPIO fixture. Substitute only hardware queries and boot publication;
# no host /boot, /efi, /etc, /sys, /var, /run, block devices or pacman database mounted.
set -euo pipefail
repo=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cat >"$work/findmnt" <<'SH'
#!/bin/sh
case "$2" in PARTUUID) echo 11111111-1111-4111-8111-111111111111;; FSROOT) echo /@;; *) exit 2;; esac
SH
cat >"$work/pacman" <<'SH'
#!/bin/sh
[ "$1" = -Qqo ] && echo fixture-kernel
SH
cat >"$work/partitions" <<'SH'
#!/bin/sh
if [ -f /boot/limine.conf ]; then printf '/boot\t/boot\n'; else printf '/efi\t/boot\n'; fi
SH
cat >"$work/verify" <<'SH'
#!/bin/sh
[ "$1" = verify ]
SH
cat >"$work/rebuild" <<'SH'
#!/usr/bin/bash
set -euo pipefail
[[ $# = 1 && $1 = fixture-kernel && ${HOME} = /root && -z ${BASH_ENV:-} && -z ${OMARCHY_BOOT_TEST:-} ]]
[[ ! -e /tmp/skip ]] || exit 0
mode=stock
if [[ -e /etc/mkinitcpio.conf.d/zz-omarchy-native-boot-logo.conf && ! -e /tmp/fallback ]]; then mode=native; fi
echo "publish $mode" >> /tmp/builds
if [[ -e /boot/limine.conf ]]; then
  p=/boot/EFI/Linux/laptop_fixture-kernel.efi
  cp "/tmp/$mode.efi" "$p.new"; mv -f "$p.new" "$p"
  [[ ! -e /tmp/wrong-ui ]] || cp /tmp/broken.efi "$p"
  printf 'path: guid(11111111-1111-4111-8111-111111111111):/EFI/Linux/%s#%s\n' "${p##*/}" "$(b2sum "$p" | cut -d' ' -f1)" > /boot/limine.conf
else
  store=/var/lib/omarchy/boot
  old=$(basename "$(readlink "$store/current/fixture-kernel")")
  case $mode in native) hash=222222222222;; stock) hash=111111111111;; esac
  img="fixture-kernel-$hash"; uki=omarchy-aaaaaaaa-$img.efi
  mkdir -p "$store/images/$img"; cp -a "$store/images/$old/." "$store/images/$img/" 2>/dev/null || [[ $img = "$old" ]]
  ln -sfn "../images/$img" "$store/current/fixture-kernel"
  if [[ $old != "$img" ]]; then
    rm -rf "$store/images/$old"; rm -f "/boot/EFI/Linux/omarchy-aaaaaaaa-$old.efi" "$store/published/omarchy-aaaaaaaa-$old.efi.key"
  fi
  printf 'omarchy\t%s\tOmarchy\n' "$uki" > "$store/entries"
  echo "default $uki" > /efi/loader/loader.conf
  echo key > "$store/published/$uki.key"
  p=/boot/EFI/Linux/$uki; cp "/tmp/$mode.efi" "$p.new"; mv "$p.new" "$p"
fi
[[ ! -e /tmp/corrupt ]] || cp /tmp/broken.efi "$p"
[[ ! -e /tmp/fail ]]
SH
chmod +x "$work"/{findmnt,pacman,partitions,verify,rebuild}
bwrap --unshare-all --cap-add CAP_SYS_ADMIN --uid 0 --gid 0 --die-with-parent --clearenv --setenv PATH /usr/bin \
  --dir /usr --ro-bind /usr/bin /usr/bin --ro-bind /usr/lib /usr/lib --symlink usr/lib /lib --symlink usr/lib /lib64 --symlink usr/bin /bin \
  --ro-bind "$work/findmnt" /usr/bin/findmnt --ro-bind "$work/pacman" /usr/bin/pacman \
  --ro-bind "$work/partitions" /usr/bin/omarchy-boot-partitions --ro-bind "$work/rebuild" /usr/bin/omarchy-boot-rebuild \
  --ro-bind "$work/verify" /usr/bin/omarchy-boot-sync --ro-bind "$repo/system/omarchy-native-boot-logo" /cli \
  --tmpfs /usr/lib/modules --tmpfs /tmp --dev /dev --proc /proc --dir /usr/share --dir /sys --dir /etc --dir /var --dir /boot --dir /efi --dir /run --chdir / -- /usr/bin/bash -seu <<'FIXTURE'
set -o pipefail
umask 022
n=omarchy-native-boot-logo
mkdir -p /usr/lib/modules/demo /etc/{initcpio/{install,hooks},mkinitcpio.conf.d,default} /run/lock /boot/EFI/Linux /var/lib/omarchy/boot /efi/loader /sys/firmware/efi/efivars
mkdir -p /usr/share/{omarchy/default/splash/ui,$n/artwork} /tmp/cpio/{usr/lib/omarchy-splash/ui,hooks}
echo fixture-kernel > /usr/lib/modules/demo/pkgbase; touch /usr/lib/modules/demo/modules.builtin
printf 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\n' > /etc/machine-id
secure=/sys/firmware/efi/efivars/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c
printf '\7\0\0\0\0' > "$secure"
var() { { printf '\7\0\0\0'; printf '%s\0' "$2" | iconv -f UTF-8 -t UTF-16LE; } > "/sys/firmware/efi/efivars/$1-4a67b082-0a4c-41cf-b6c7-440b29bb8c4f"; }
var LoaderDevicePartUUID 11111111-1111-4111-8111-111111111111; var StubDevicePartUUID 11111111-1111-4111-8111-111111111111
var LoaderInfo 'Limine 12'; var LoaderImageIdentifier '\EFI\BOOT\BOOTX64.EFI'
var StubImageIdentifier '\EFI\Linux\laptop_fixture-kernel.efi'
cat >/etc/default/limine <<'CONF'
ESP_PATH="/boot"
ENABLE_UKI=yes
CUSTOM_UKI_NAME=laptop
CONF
stock=/usr/share/omarchy/default/splash
for file in answer ui/Password.qml ui/Splash.qml; do printf 'stock %s\n' "$file" > "$stock/$file"; done
cp -r "$stock/." /tmp/cpio/usr/lib/omarchy-splash/
echo 'stock encrypt hook' > /etc/initcpio/hooks/encrypt; cp /etc/initcpio/hooks/encrypt /tmp/cpio/hooks/encrypt
echo 'fixture late hook' > /etc/initcpio/hooks/$n
cat >/usr/share/$n/artwork/prepare <<'SH'
#!/bin/sh
[ ! -e /tmp/fallback ] || exit 1
mkdir "$4"
for f in Splash.qml NativeBootFace.qml firmware-logo.bmp startup-cover.qml stock.sha256; do echo "custom $f" > "$4/$f"; done
SH
chmod +x /usr/share/$n/artwork/prepare
# Real early microcode cpio followed by a compressed main cpio, embedded in the PE stub.
mkdir /tmp/early; touch /tmp/early/early_cpio
(cd /tmp/early && bsdtar --format=newc -cf /tmp/early.cpio early_cpio)
mkuki() {
  (cd /tmp/cpio && bsdtar --format=newc -czf /tmp/main.cpio .)
  cat /tmp/early.cpio /tmp/main.cpio >/tmp/initrd
  local stub=/usr/lib/systemd/boot/efi/linuxx64.efi.stub
  local base=$(objdump -p "$stub" | awk '$1 == "ImageBase" { print $2 }')
  printf 'fixture kernel payload' >/usr/lib/modules/demo/vmlinuz
  objcopy --add-section .initrd=/tmp/initrd --change-section-vma .initrd=$((16#$base + 0x100000)) \
    --set-section-flags .initrd=alloc,load,readonly,data,contents --add-section .linux=/usr/lib/modules/demo/vmlinuz \
    --change-section-vma .linux=$((16#$base + 0x200000)) --set-section-flags .linux=alloc,load,readonly,data,contents "$stub" "/tmp/$1.efi"
}
mkuki stock
/usr/share/$n/artwork/prepare a b c /tmp/prepared
cp /tmp/prepared/* /tmp/cpio/usr/lib/omarchy-splash/ui/; cp /etc/initcpio/hooks/$n /tmp/cpio/hooks/$n
mkuki native
printf 'wrong password UI' >/tmp/cpio/usr/lib/omarchy-splash/ui/Password.qml; mkuki broken
p=/boot/EFI/Linux/laptop_fixture-kernel.efi; cp /tmp/stock.efi "$p"; printf 'path: boot():/EFI/Linux/%s\n' "${p##*/}" >/boot/limine.conf
conf=/etc/mkinitcpio.conf.d/zz-$n.conf
bad() { if /cli "$1"; then echo "unexpected success: $1" >&2; exit 1; fi; }
# Prove no rebuild or real root invocation occurs on inert hook and refused preflights.
/cli disable; touch /etc/initcpio/install/local-xps-splash; bad enable; rm /etc/initcpio/install/local-xps-splash
var StubDevicePartUUID 99999999-1111-4111-8111-111111111111; bad enable
var StubDevicePartUUID 11111111-1111-4111-8111-111111111111
printf '\7\0\0\0\1' > "$secure"; bad enable; printf '\7\0\0\0\0' > "$secure"
[[ ! -e /tmp/builds && ! -e $conf ]]
/cli probe | grep -F "Published UKI: $p"; test ! -e /tmp/builds; test ! -e "$conf"
OMARCHY_BOOT_TEST=1 HOME=/tmp /cli enable; cmp "$p" /tmp/native.efi; test -s "$conf"
# Model a publisher which exits zero without publishing, then one which publishes the wrong payload.
touch /tmp/skip; bad refresh; rm /tmp/skip; cmp "$p" /tmp/native.efi
cp /boot/limine.conf /tmp/good.conf; touch /tmp/corrupt; bad disable; rm /tmp/corrupt
cmp /boot/limine.conf /tmp/good.conf; cmp "$p" /tmp/native.efi; test -s "$conf"
touch /tmp/wrong-ui; bad refresh; rm /tmp/wrong-ui
cmp /boot/limine.conf /tmp/good.conf; cmp "$p" /tmp/native.efi
# Pacman removal must still restore stock if the managed drop-in was manually removed.
rm "$conf"; /cli disable; cmp "$p" /tmp/stock.efi; test ! -e "$conf"
touch /tmp/fallback; /cli enable | grep 'stock fallback'; cmp "$p" /tmp/stock.efi; /cli disable; rm /tmp/fallback
# Separate ESP /efi and $BOOT /boot. Content-addressed publication rotates the path, link and default;
# injected failure deletes the former store object just as a real sync's GC may do.
rm /boot/limine.conf; store=/var/lib/omarchy/boot; mkdir -p "$store"/{images/fixture-kernel-111111111111,current,published}
echo phase=active > "$store/state"; img=fixture-kernel-111111111111; uki=omarchy-aaaaaaaa-$img.efi
printf 'omarchy\t%s\tOmarchy\n' "$uki" > "$store/entries"; echo "default $uki" > /efi/loader/loader.conf
for f in manifest vmlinuz initramfs.img; do echo "good $f" > "$store/images/$img/$f"; done
ln -s "../images/$img" "$store/current/fixture-kernel"; echo key > "$store/published/$uki.key"; cp /tmp/stock.efi "/boot/EFI/Linux/$uki"
var StubImageIdentifier "\\EFI\\Linux\\$uki"; var LoaderInfo 'systemd-boot 259'; var LoaderEntrySelected "$uki"
/cli probe | grep -F "Published UKI: /boot/EFI/Linux/$uki"
oldentries=$(cat "$store/entries"); touch /tmp/fail; bad enable; rm /tmp/fail
test ! -e "$conf"; cmp "/boot/EFI/Linux/$uki" /tmp/stock.efi; [[ $(cat "$store/entries") = "$oldentries" ]]
[[ $(readlink "$store/current/fixture-kernel") = "../images/$img" && $(cat "/efi/loader/loader.conf") = "default $uki" ]]
[[ $(cat "$store/images/$img/initramfs.img") = 'good initramfs.img' && $(cat "$store/published/$uki.key") = key ]]
test ! -e "$store/images/fixture-kernel-222222222222"; test ! -e /boot/EFI/Linux/omarchy-aaaaaaaa-fixture-kernel-222222222222.efi
/cli enable; cmp /tmp/native.efi /boot/EFI/Linux/omarchy-aaaaaaaa-fixture-kernel-222222222222.efi; /cli disable; cmp /tmp/stock.efi "/boot/EFI/Linux/$uki"
echo phase=trial > "$store/state"; bad enable; test ! -e "$conf"
echo 'Lifecycle fixture passed (Limine + systemd-boot UKI publication and rollback).'
FIXTURE
