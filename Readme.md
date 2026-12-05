# Omarchy Native Boot Logo

An Arch Linux package for Omarchy that keeps the laptop's own firmware logo on screen from disk unlock until the desktop is ready. It changes the presentation, not disk encryption or authentication. It is not a shell widget: the first screen appears before the desktop shell starts.

## Intended boot sequence

1. Show the machine's UEFI boot logo (from ACPI BGRT) on black. If no usable image is available, keep the stock Omarchy splash.
2. At disk unlock, show a single underline one third of the screen height above the bottom edge. Center the masked password dots over the line.
3. After submission, show a 150-logical-pixel progress bar at the same height. The desktop startup cover continues from the progress reported by the early splash, with the same logo and bar geometry, then reveals the desktop.

The early splash still handles keyboard layout, password editing, submission and retries. The late cover uses the artwork from **this boot**, takes over the existing progress value and exits on Omarchy's normal desktop reveal signal. No manufacturer image or password is stored in the package.

## Is this supported on my machine?

- Target: Omarchy's graphical `omarchy-splash` + `encrypt` hooks and Hyprland desktop cover. The packaged adapters recognize the stock splash layouts shipped in Omarchy **4.6.0**. A different layout, unusable BGRT, rotated logo or ambiguous display geometry leaves the stock interface in place. Plymouth, login greeters and lock screens are not modified.
- Activation is for a normally booted, single managed **Limine or systemd-boot UKI** configuration. The command discovers the running image and its device from EFI, the installed kernel packages, and the active loader's configuration. Bootloader transitions, recovery/snapshot boots, ambiguous targets and unsupported configurations are not safe places to activate it.
- Activation refuses enabled Secure Boot rather than certifying a UKI signature it has not verified. If you use TPM-bound unlocking, have the disk recovery passphrase and a recovery USB available before changing measured boot files.

## Build and install

From this checkout on Arch/Omarchy, as a normal user with `base-devel` installed:

```sh
make package
sudo pacman -U ./omarchy-native-boot-logo-0.1.0-1-any.pkg.tar.zst
```

`make` creates a deterministic local source tarball; `makepkg` verifies its SHA-256 and stages only the package files. Installing the package alone does **not** enable it, rebuild a boot image or edit anyone's home directory.

```sh
sudo omarchy-native-boot-logo probe # read-only: show the detected targets, artwork and conflicts
native-boot-logo-user enable       # run as the desktop user, without sudo
sudo omarchy-native-boot-logo enable
```

Reboot normally **after** the command verifies the published boot images. A message reporting *stock fallback* means the boot image was checked but the native artwork was not enabled. The user command refuses to replace an existing `~/.config/default/hypr/autostart.lua`. Back up that override first, or have it select `/usr/share/omarchy-native-boot-logo/session/launch-shell` only while that file is executable and use the stock `omarchy-launch-shell` otherwise.

### Migrating the earlier local XPS prototype

Do not layer the package over the prototype. It patched the same QML and installed a user autostart override. Run `probe` first: a conflict with `local-xps-splash` is expected, but resolve any *other* incompatibility before disturbing the working installation. On that installation only:

1. Back up `~/.config/default/hypr/autostart.lua`, `/etc/initcpio/install/local-xps-splash`, `/etc/initcpio/xps-splash/` and `/etc/mkinitcpio.conf.d/zz-local-xps-splash.conf` **outside** the active hook/config directories; move those prototype entries aside. Keep the original `~/.local/share/omarchy-xps-splash/` until migration is complete.
2. Rebuild the original splash with `sudo omarchy-boot-rebuild`. Verify a normal boot with the stock unlock screen before enabling the package.
3. Run the two enable commands above. To return to the prototype, disable the package first, restore your backed-up entries, and rebuild with Omarchy. Do not restore a stale UKI from a different kernel version.

## Updates, removal and recovery

`sudo omarchy-native-boot-logo refresh` rebuilds and verifies an already enabled installation. Normal kernel rebuilds pick up the mkinitcpio configuration automatically. The late launcher rechecks compatibility against the currently installed Omarchy: an old image cannot silently force an obsolete cover onto a newer shell.

```sh
native-boot-logo-user status
native-boot-logo-user disable      # removes only this package's user link
sudo omarchy-native-boot-logo disable
sudo pacman -R omarchy-native-boot-logo
```

Disable rebuilds and verifies the stock unlock path. Direct `pacman -R` also runs this step before removing the system files and aborts if it fails. It does not remove files from user homes. The next boot after a successful disable uses the original splash.

The system command keeps a rollback journal under `/var/lib/omarchy-native-boot-logo/rollback` during publication. If rebuilding or checking the new image fails, it attempts to restore the previous configuration and boot files. **If it reports incomplete rollback or an interrupted transaction, do not reboot or delete the journal.** Its `manifest.json` maps original paths to saved files, symlinks and previously absent entries; use that record and the recovery environment to restore the previous boot configuration.

## Development checks

```sh
python tests/artwork.py             # synthetic firmware, display geometry, upstream compatibility
tests/session.sh                    # user opt-in, existing overrides, stale handoffs
python tests/render.py              # render both frames and exercise the real reveal protocol
tests/lifecycle.sh                  # disposable UKIs, publication, failure and rollback
tests/package.sh ./omarchy-native-boot-logo-0.1.0-1-any.pkg.tar.zst
```

The render check uses `bubblewrap`, `sway`, `quickshell`, `wtype` and `grim` on a private display; it never requests a real password. The pacman transaction check uses a disposable mount namespace. No test targets the host ESP.

Omarchy source excerpts in the patches retain the [upstream MIT notice](LICENSE.omarchy). No separate distribution license has been selected for the project's original code.

See the [development guidelines](AGENTS.md) and [changelog](Changelog.md).
