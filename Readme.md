# Omarchy Native Boot Logo

A planned Arch Linux package for Omarchy that keeps the laptop's own firmware logo on screen from disk unlock until the desktop is ready. It changes the presentation, not disk encryption or authentication. It is not a shell widget: the first screen appears before the desktop shell starts.

**Status:** repository scaffold. There is no installable package or installation command yet.

## Intended boot sequence

1. Show the machine's UEFI boot logo (from ACPI BGRT) on black. If no usable image is available, keep the stock Omarchy splash.
2. At disk unlock, show a single underline one third of the screen height above the bottom edge. Center the masked password dots over the line.
3. After submission, show a 150-logical-pixel progress bar at the same height. The desktop startup cover continues from the progress reported by the early splash, with the same logo and bar geometry, then reveals the desktop.

No manufacturer artwork is distributed with the project. The planned installer must discover the active boot image instead of assuming a machine-specific path, and removal must restore Omarchy's original presentation.

See the [development guidelines](AGENTS.md) and [changelog](Changelog.md).
