# Vaector on 64-bit ARM, and the reMarkable Paper Pro

`tools/vaector_arm64.sh WORK AETHER_UI` makes, on an x86-64 Debian or Ubuntu,
a folder with Vaector, `rexx`, the sample scripts, GTK 4 and every other library
they need, for 64-bit ARM Linux. It is copied whole, needs nothing of the
device but a kernel and a display, and is started by `vaector/vaector FILE`.

Tried on 2027-01-02 under `qemu-user` on x86-64: with Xvfb as its display the
whole window test passes (286 checks), and `rexx` runs scripts; and it starts
under Wayland (weston, headless) with the desktop's fonts, icons, schemas and
keymaps hidden, as on a device that has none. **It has run on no ARM device.**
How fast it is on one is not known.

`DRIVER=1` builds in aether-ui's test driver, for the window test:
`tools/test_vaector_window.sh WORK/vaector/vaector`, with `qemu-user-static`.

## What the script works round

Two things of Aether's cross-build, both in [aether-issues](aether-issues.md):
an imported library is left off the link, and a library's soname is the path it
was written to. And zlib and TLS are left out of a cross-build unless
`CROSSBUILD_SYSROOT` has them; without, Vaector starts, and then can neither
write a PNG nor fetch an icon.

## The Paper Pro

Its system (reMarkable OS, 64-bit ARM) has Qt and no GTK, which is why all of it
is brought. Read on 2027-01-02, and not tried:

- [Developer mode](https://developer.remarkable.com/documentation/developer-mode)
  must be on. Turning it on **erases the tablet**, weakens its security, and
  shows a warning at each start.
- [remarkable-wayland-appload](https://github.com/cyprienruffino/remarkable-wayland)
  shows GTK and other Wayland programs in a window of AppLoad's, a launcher
  others wrote. It refreshes what has changed; touch is touch, the pen is a
  mouse, and the pen's pressure is not passed on.
- An entry of its own is a folder in `/home/root/xovi/exthome/appload/` with an
  `external.manifest.json`, whose `args` are `["--", "/home/root/apps/vaector/vaector"]`.

What Vaector would want there, and has not: a layout for a tall screen; no
fades, dimming or redrawing of the page at each step of a drag, for a screen that
is slow to change; lines and greys made for its colours; the pen's pressure.

The reMarkable 1 and 2 are 32-bit ARM, which the script does not make.
