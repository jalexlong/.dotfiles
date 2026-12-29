# Security key

The everyday security key is a Ledger Nano S Plus with two apps: Security Key
(FIDO2) and OpenPGP. A YubiKey is the backup. FIDO2 works without setup. The
OpenPGP app needs a few changes on Linux before `gpg --card-status` sees it,
and `./install.sh popos` makes them.

This page covers the card reader setup only. No key, PIN or key ID goes in
this repo.

## What the popos profile does

After the apt step, `scripts/setup-ledger-openpgp.sh` runs. Each step is
skipped when it is already done, so a re-run changes nothing.

1. apt installs `scdaemon`, `pcscd` and `libccid` (`packages/apt-popos.txt`).
   `libccid` is named because `pcscd` only recommends it, and
   `--no-recommends` would leave it out.
2. It enables `pcscd.socket`.
3. It adds the Nano S Plus to libccid's device list (see below), then
   restarts `pcscd`. No change, no restart.
4. It adds `disable-ccid` to `~/.gnupg/scdaemon.conf`.

To see what it would do, or to run it by itself:

```bash
~/.dotfiles/scripts/setup-ledger-openpgp.sh --dry-run
~/.dotfiles/scripts/setup-ledger-openpgp.sh
```

Then open the OpenPGP app on the Nano and check:

```bash
gpg --card-status
```

## Why each change is needed

**`disable-ccid`.** GnuPG's `scdaemon` has its own CCID driver and uses it
first. That driver refuses the Nano with "requires T=1, TPDU or APDU level
exchange", because the Nano offers T=0 only. With `disable-ccid`, `scdaemon`
goes through `pcscd` and libccid, which accept the Nano.

**The device list.** libccid knows a reader only by its USB vendor and
product ID. libccid 1.5.5 (Ubuntu 24.04) lists the Nano S Plus as
`2c97:5009`, but with the OpenPGP app open it shows up as `2c97:5000`, so
`pcscd` ignores it. Check with `lsusb | grep 2c97`.

The list is `/etc/libccid_Info.plist`, a dpkg conffile.
`/usr/lib/pcsc/drivers/ifd-ccid.bundle/Contents/Info.plist` is a symlink to
it. The plist holds three parallel arrays, `ifdVendorID`, `ifdProductID` and
`ifdFriendlyName`, and entry *n* of each describes one device. The script:

- does nothing if some entry *n* already has `0x2C97` and `0x5000`
- stops if the three arrays are not the same length
- adds `0x2C97`, `0x5000` and `Ledger Nano S Plus` at the end of all three
  arrays, so the new entry has the same index in each
- copies the file to `/etc/libccid_Info.plist.orig` before its first change
  (an existing `.orig` is kept)
- writes the file in place; the symlink is never touched

It does not copy a whole plist from this repo. That would remove devices that
later libccid releases add.

### When libccid is upgraded

Because the conffile is changed, a libccid upgrade asks whether to keep your
version or take the package's. Either answer works: if you take the
package's, re-run `./install.sh popos` (or the script) to add the entry
again. If a later libccid lists `0x5000` itself, the script sees it and
changes nothing.

To undo the change by hand:

```bash
sudo cp /etc/libccid_Info.plist.orig /etc/libccid_Info.plist
sudo systemctl restart pcscd
```

## macOS

Not covered yet: on a Mac the script says so and skips. macOS has its own
CCID driver and smart card stack, so the Linux steps do not carry over. This
needs its own investigation (GnuPG from Homebrew, whether macOS's CCID driver
accepts the Nano, and whether `disable-ccid` is still needed).
