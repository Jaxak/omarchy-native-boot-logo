# Development guidelines

Read [the intended boot sequence](Readme.md#intended-boot-sequence) before changing either splash stage. The handoff is part of the interface: check both frames at the same output size and scale.

- Keep password entry, verification and retries in Omarchy's stock unlock path. The shared visual component needs progress and screen geometry, never the passphrase.
- Discover firmware artwork, display geometry and the active boot backend on the target system. Keep the original splash usable when the firmware image is missing or an upstream layout is incompatible.
- Build as an unprivileged user. Stage package contents under `pkgdir`; building must not change the running desktop or its boot images.
- Exercise installation, failed rebuild and removal in a disposable system. Verify the published boot image and the restored stock prompt before treating rollback as working.
