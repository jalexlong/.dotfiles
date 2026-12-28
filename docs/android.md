# Android phone over USB

The `android-bridge` package adds `droid`, a small command for everyday phone
tasks from the keyboard: send a text, mirror the screen, type on the phone,
copy files. Everything goes over a USB cable with `adb` and `scrcpy`, so no
Wi-Fi, Bluetooth, cloud service or companion app is involved.

It belongs to **no profile**, like `local-ai`: `./install.sh` never applies
it, and nothing in `common` refers to it.

## Setup

On the computer:

```bash
sudo apt install adb scrcpy
sudo usermod -aG plugdev "$USER"   # adb needs it; log out and in afterwards
stow -v -S --no-folding -d "$HOME/.dotfiles" -t "$HOME" android-bridge
```

On the phone (tested on a Pixel 8 with GrapheneOS):

1. Settings → About phone → tap **Build number** seven times.
2. Settings → System → Developer options → turn on **USB debugging**.
3. Plug in the cable and tap **Allow** on the prompt.

Then `droid check` should say the phone is connected and ready.

Turn USB debugging off again when you are not using it. `droid type` works
without it.

## Commands

```text
droid sms +15551234567 "I'm sharing this :) https://example.com"
droid mirror                 # control the phone in a window, its screen off
droid type                   # computer keyboard and mouse act on the phone
droid push notes.pdf         # to /sdcard/Download/
droid pull /sdcard/DCIM/Camera/ ~/Pictures/phone/
droid check
```

`droid sms` opens the phone's messaging app with the number and text filled
in. You still tap **Send** on the phone (or in `droid mirror`); Android does
not let an app send a text without a tap unless it is the default SMS app.

`droid mirror` and `droid type` pass any extra arguments on to `scrcpy`.

With more than one device attached, set `ANDROID_SERIAL` to the serial that
`adb devices` shows.

## Why the quoting is done for you

`adb shell` joins its arguments into one string and hands it to the phone's
own shell, which parses it **again**. Quotes that protected the message on the
computer are gone by then, so this fails on the phone:

```bash
adb shell am start -a android.intent.action.SENDTO -d sms:+15551234567 \
    --es sms_body "I hope it helps! :)"
# /system/bin/sh: syntax error: unexpected ')'
```

`droid sms` wraps the message in single quotes for the phone's shell and
escapes any apostrophes in it, so any text works, including `'`, `&`, `$` and
`)`.

## scrcpy versions

Pop!_OS 24.04 ships scrcpy 1.25. Audio forwarding (and `--no-audio`) came in
2.0, and `--keyboard=uhid` in 2.4, so `droid` avoids options 1.25 lacks:
`mirror` adds `--no-audio` only on 2.0 or newer, and `type` uses `--otg`, which
both versions have.

## Troubleshooting

### `no permissions (user is not in the plugdev group)`

Add yourself to `plugdev` (see Setup), then log out and back in. To use it in
one terminal right away, run `newgrp plugdev` there, replug the phone, and
`adb kill-server`.

### `unauthorized`

The phone is waiting for you to tap **Allow** on the USB debugging prompt.
Unlock it; if the prompt is gone, replug the cable.

## Removing it

```bash
stow -v -D -d "$HOME/.dotfiles" -t "$HOME" android-bridge
```
