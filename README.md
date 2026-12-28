<h1 align="center">S1 Dash</h1>
<p align="center">A custom, animated dashboard for Ola S1 electric scooters, built on OpenDash</p>

> **S1 Dash is an independent community project. It is not made, endorsed or supported by Ola Electric, and it is not an official OpenDash release.** Read the [disclaimer](#disclaimer) before you install it.

## Table of Contents

- [What This Is](#what-this-is)
- [How S1 Dash Differs from OpenDash](#how-s1-dash-differs-from-opendash)
- [Features](#features)
- [Supported Scooters](#supported-scooters)
- [Safety First](#safety-first)
- [Before You Install](#before-you-install)
- [Installing](#installing)
- [Updating](#updating)
- [Scooter Firmware Updates](#scooter-firmware-updates)
- [Going Back to the Stock Dashboard](#going-back-to-the-stock-dashboard)
- [Pulling Logs for a Bug Report](#pulling-logs-for-a-bug-report)
- [Privacy](#privacy)
- [Building from Source](#building-from-source)
- [Credits](#credits)
- [Disclaimer](#disclaimer)
- [Trademarks](#trademarks)
- [License](#license)

## What This Is

Ola S1 scooters with a touchscreen dashboard run Android on it. S1 Dash is an Android app that runs on that screen in place of the stock dashboard.

S1 Dash is a fork of [OpenDash](https://github.com/abhijithvijayan/opendash) by Abhijith Vijayan. OpenDash does the hard part: talking to the scooter's own software, the lock screen, the safety screens, charging, settings and diagnostics. S1 Dash keeps all of that and adds its own look on top.

S1 Dash is only a screen. It shows what the scooter reports and asks the scooter's own software to do things, the same way the stock dashboard does. The motor, brakes, battery management and locking stay with the scooter's own controllers, which S1 Dash does not change.

## How S1 Dash Differs from OpenDash

- **Its own app.** The package id is `io.github.nivas001.s1dash` and the app is called S1 Dash, so it installs next to OpenDash instead of over it. It checks this repository's releases for its own updates.
- **No OTA Shield install or switch-on.** OpenDash can install [OTA Shield](https://codeberg.org/pitzel/ota-shield) from its Apps screen and start its block. S1 Dash does neither, because blocking firmware updates also blocks safety and recall fixes. If you install OTA Shield yourself, S1 Dash still shows its status in **Settings → Updates**.
- **Full animated layouts.** Complete riding screens with their own animation for every drive mode, a start-up animation, day and night looks, an unlock animation on the lock screen, and an engine sound to suit: Pulse, RS Blades, Ribbon, Ember, Warp, Terrain, Dragon Gate, Mixtape, Roar, Departures, Turbo, Big Wave, Black Hole, Horn OK, Multiball, Other Side and Duck Dash. Pick one in **Settings → Display → Layout**. The eleven animated layouts also play short sounds of their own, and a quiet loop that follows your speed. Every one shows a green plate while cruise holds, and has its own turn signal animation.
- **Android Auto on every full layout.** One key opens it, parked or riding.

Everything else works as it does in OpenDash.

## Features

Inherited from OpenDash:

- **Riding screen**: speed, drive mode, battery and range, power and regen, odometer and trip, tell-tales and turn signals, cruise and hill-hold state, reverse, km or miles
- **Lock screen**: passcode keypad, lockout after wrong attempts, passcode change, handlebar-lock prompts
- **Safety screens**: side stand, fall, accident prompt, alarm, tow and tamper, emergency sheet. They always draw on top, even over another app
- **Charging**: time to full, charger type, charging power, energy added, charge history
- **Settings**: riding features, sounds, display, formats, vehicle information
- **Themes**: light and dark themes switched by time of day, custom accents, automatic brightness
- **Bluetooth, media and calls**: pair a phone, now-playing controls, incoming and active call screens
- **Control panel**: quick actions, trunk, trip statistics, a performance page
- **Diagnostics**: live battery cells and temperatures, fault flags, stored trouble codes (read only, never cleared)
- **Battery health**: state of health, measured capacity, weak-cell warning, a range learned from your own rides
- **Apps**: an app launcher, Android Auto and CarPlay projection apps, and a small "dash island" that keeps speed and warnings visible over another app
- **Self-update**: checks this repository's releases and installs through Android's own installer, with its confirmation screen
- **Recovery**: safe mode after repeated crashes, and a way back to the stock dashboard

## Supported Scooters

S1 Dash reads what it needs from the stock software on the scooter it runs on, like OpenDash. It is being built and ridden on an **S1 Pro Gen 1**. OpenDash has been beta tested on Gen 1, Gen 2 and Gen 3; S1 Dash has not been tested on those yet.

On a software build nobody has ridden, S1 Dash shows the scooter's data but holds back every command to the scooter until you allow it on screen, as OpenDash does.

## Safety First

These come from OpenDash and stay in S1 Dash:

- Safety screens (side stand, faults, low battery, fall, alarm) always draw on top of everything else.
- Commands that change the scooter's state are only sent when the scooter has proven it is stopped, never on a speed reading alone. The trunk key is hidden while riding and only opens a closed trunk; the trunk closes when you press the seat down.
- Commands are held back on software builds nobody has ridden yet.
- S1 Dash never downloads, installs, accepts or blocks a scooter firmware update. It only tells you that one is waiting.
- S1 Dash updates itself only through Android's installer, with its confirmation screen. Nothing is installed silently.
- If S1 Dash keeps crashing, it starts in a safe mode and offers the way back to the stock dashboard.

Ride as you would with the stock dashboard. If anything on screen looks wrong, stop somewhere safe and switch back to the stock dashboard.

## Before You Install

- **You need adb access to the scooter's head unit.** The scooter does not offer this out of the box. How to get it on a Gen 1 is described in [ola-s1-pro-gen1](https://github.com/abhijithvijayan/ola-s1-pro-gen1#getting-access). Only do this on a scooter you own.
- **The stock dashboard stops while S1 Dash is the home screen.** On Gen 1, a few stock services are started only by the stock dashboard and do not run: cloud notifications, AI range, AI indicator auto-off, group rides and the built-in navigation.
- **Everything behind the dashboard keeps running as before**: telemetry, remote commands from the phone app, the scooter's firmware updater, the motor sound and chimes.
- **It may affect your warranty.** Read the [disclaimer](#disclaimer).

## Installing

[OpenDash Companion](https://github.com/abhijithvijayan/opendash-companion) installs only official OpenDash releases, so it does not install S1 Dash. Use a computer, or an app such as [Axiom](https://codeberg.org/pitzel/axiom) that installs an APK you downloaded.

### With a computer

1. **Get the tools:** Git and ADB (`sudo apt install git android-tools-adb` on Linux, `brew install git android-platform-tools` on macOS, [Platform Tools](https://developer.android.com/tools/releases/platform-tools) on Windows; run the scripts from Git Bash or WSL).
2. **Connect to the scooter.** Put your computer on the same Wi-Fi as the scooter, authorise adb on it (see [Before You Install](#before-you-install)), then check it answers:

   ```bash
   adb connect <scooter-ip>:5555
   adb -s <scooter-ip>:5555 shell echo ok
   ```

3. **Download** the latest `opendash-<version>.apk` from this repository's [Releases](https://github.com/Nivas001/s1-dash/releases/latest) into a folder. (The file keeps OpenDash's name so self-update keeps working.)
4. **Install:**

   ```bash
   git clone https://github.com/Nivas001/s1-dash.git
   cd s1-dash
   bash scripts/install.sh <scooter-ip> <folder-with-the-apk>
   ```

   The script installs the newest APK in that folder, puts back the scooter's own display density, turns off the screensaver, makes S1 Dash the home screen and starts it. Pass `--no-home` to install without making it the home screen.

S1 Dash and OpenDash are signed with different keys and have different package ids. Install one or the other as the home screen.

## Updating

S1 Dash checks this repository's releases by itself and offers a new version in **Settings → Updates**, only while the scooter is parked. It hands the download to Android's installer, which asks you to confirm. From a computer, run `scripts/install.sh` with a newer APK at any time.

## Scooter Firmware Updates

S1 Dash never downloads, installs, accepts or blocks a firmware update for the scooter. When the scooter says one is waiting, S1 Dash tells you, and you can open the stock dashboard to install it.

## Going Back to the Stock Dashboard

```bash
bash scripts/uninstall.sh <scooter-ip>
```

To keep S1 Dash installed but switch the home screen back to stock:

```bash
adb -s <scooter-ip>:5555 shell cmd package set-home-activity com.olaelectric.hmiclient/.MainActivity
```

S1 Dash can also open the stock dashboard from **Settings → Developer**.

## Pulling Logs for a Bug Report

```bash
bash scripts/pull-logs.sh <scooter-ip>
```

The logs land in `logs/logs-<date-time>/`. Identifiers such as the VIN, serial numbers, phone names and network names are left out or masked before anything is written. Still, read them before posting publicly. Attach them to an [issue](https://github.com/Nivas001/s1-dash/issues/new) with what you were doing and roughly when.

## Privacy

- S1 Dash has no account and no analytics service.
- **No install count.** OpenDash's anonymous weekly install count is sent only by official OpenDash releases. S1 Dash builds send nothing, anywhere.
- S1 Dash only talks to GitHub, to check for its own updates and those of the apps it offers, and uses Cloudflare's public DNS when the mobile network's own DNS fails. None of these requests carries anything about the rider or the scooter.
- The stock software behind the dashboard keeps reporting to the manufacturer exactly as it does with the stock dashboard. S1 Dash neither adds to nor blocks that.

## Building from Source

S1 Dash is a Flutter app (Flutter 3.50). You do not need a scooter to work on the interface: without one, it runs on mock data, with a developer panel (bottom right) to drive speed, modes, charging and more.

```bash
flutter pub get
flutter run -d chrome     # the dashboard in a browser, on mock data
flutter test
flutter analyze
```

To build and install your own build on a scooter (adb authorised as above):

```bash
bash scripts/deploy.sh <scooter-ip>
```

Release builds are signed by the release workflow with this repository's own key, from the `RELEASE_KEYSTORE_BASE64`, `RELEASE_STORE_PASSWORD`, `RELEASE_KEY_ALIAS`, `RELEASE_KEY_PASSWORD` and `RELEASE_CERT_SHA256` repository secrets. A build signed with one key cannot be installed over a build signed with another; uninstall first when switching.

## Credits

- **[OpenDash](https://github.com/abhijithvijayan/opendash)** by [Abhijith Vijayan](https://github.com/abhijithvijayan), which S1 Dash is built on. If you find S1 Dash useful, consider [supporting OpenDash](https://github.com/abhijithvijayan/opendash#readme).
- OpenDash's beta testers, including Sid and Jacob ([pitzel](https://codeberg.org/pitzel)).
- The **Carbon GT**, **Neon Pulse**, **Emerald Stealth**, **Crimson Track** and **Glacier Light** colour themes were adapted in OpenDash from a community theme patch by [@jbadboy007](https://github.com/jbadboy007).
- The font is [Archivo](https://fonts.google.com/specimen/Archivo), under the SIL Open Font License. Two layouts add their own: [Bricolage Grotesque](https://fonts.google.com/specimen/Bricolage+Grotesque) and [Inter](https://fonts.google.com/specimen/Inter) (Dragon Gate), and [Righteous](https://fonts.google.com/specimen/Righteous) (Mixtape), under the same licence, and [Permanent Marker](https://fonts.google.com/specimen/Permanent+Marker) (Mixtape), under the Apache License 2.0. Four more use [Bowlby One](https://fonts.google.com/specimen/Bowlby+One) (Roar), [Barlow Condensed](https://fonts.google.com/specimen/Barlow+Condensed) (Departures), [Press Start 2P](https://fonts.google.com/specimen/Press+Start+2P) (Turbo) and [Lilita One](https://fonts.google.com/specimen/Lilita+One) (Big Wave and Duck Dash), all under the SIL Open Font License. Horn OK uses [Shrikhand](https://fonts.google.com/specimen/Shrikhand), also under the SIL Open Font License. Black Hole, Multiball and Other Side reuse the faces above.
- Turbo's car is made from [Car Concept](https://github.com/KhronosGroup/glTF-Sample-Assets/tree/main/Models/CarConcept), © 2024 Darmstadt Graphics Group GmbH, under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/): repainted, its logos removed, and turned into pixel art. Its trees and rocks are made from [Poly Haven](https://polyhaven.com) models (CC0). See `assets/layouts/CREDITS.md`.
- The layout sounds are synthesised by `tool/sounds/make_cues.py`. Nothing in them is sampled.

## Disclaimer

S1 Dash is provided **as is**, without warranty of any kind, and you use it **entirely at your own risk**.

- It is an independent, free and open-source community project. It is not made, endorsed, sponsored or supported by Ola Electric Mobility Ltd. or any of its affiliates, and it is not an official OpenDash release.
- Installing it requires access to your scooter's head unit that the manufacturer does not offer. Doing so, or running a third-party dashboard, may void your warranty, and the manufacturer or its service centres may refuse support while it is installed.
- A manufacturer software update may change or remove S1 Dash, or stop it from working.
- A dashboard shows information that matters while riding. S1 Dash may show something wrong or miss something the stock dashboard would show. Do not rely on it alone, keep your eyes on the road, and follow the traffic laws where you ride.
- Use it only on a scooter you own, or with the owner's permission.
- The authors and contributors are not liable for any damage to your scooter, injury, loss, fine, or any other consequence of using it.

**What is in this repository.** S1 Dash is OpenDash's original work plus changes made here. It contains no code, firmware, images, sounds or fonts from Ola Electric or from the scooter's software. To work with the scooter it uses facts learned by the OpenDash authors by studying a scooter they own, for interoperability only.

## Trademarks

Ola, Ola Electric, S1, S1 Pro and MoveOS are trademarks of their respective owners. They are used here only to say which scooters S1 Dash works with. That use does not imply any affiliation with or endorsement by them.

Android, Android Auto and Flutter are trademarks of Google LLC. CarPlay is a trademark of Apple Inc.

## License

Copyright © Abhijith Vijayan (OpenDash), and the S1 Dash contributors for the changes made here.

S1 Dash is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.

S1 Dash is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the [GNU General Public License](license) for more details.

If you share a modified build of S1 Dash, the license requires you to publish its source under the same terms.
