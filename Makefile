# Local, offline source distribution for the Arch recipe. Normalize metadata
# so makepkg verifies the same tarball across worktrees and user umasks.
distname := $(shell bash -c 'source PKGBUILD; echo "$$pkgname-$$pkgver"')
archive := $(distname).tar
inputs := $(sort artwork/prepare artwork/visual.patch artwork/cover.patch artwork/NativeBootFace.qml.in initcpio/install/omarchy-native-boot-logo initcpio/hooks/omarchy-native-boot-logo session/autostart.lua session/launch-shell session/native-boot-logo-user system/omarchy-native-boot-logo $(wildcard system/*.hook) AGENTS.md README.md CHANGELOG.md LICENSE LICENSE.omarchy)

.PHONY: package dist
package: dist
	makepkg --force

dist: $(archive)

$(archive): $(inputs) Makefile
	LC_ALL=C tar --sort=name --format=gnu --owner=0 --group=0 --numeric-owner --mode=0644 --mtime=@0 --transform='s,^,$(distname)/,' -cf $@.tmp -- $(inputs)
	mv -- $@.tmp $@
