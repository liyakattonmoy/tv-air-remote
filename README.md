# TV Remote

A small SwiftUI iPhone remote for LG webOS TVs. Move your phone to steer the pointer, or use it as a touchpad.

Made with Claude Code.

## Want a ready-made remote?

I recommend [Open Remote For LG](https://apps.apple.com/us/app/open-remote-for-lg/id6832146804). It's a separate, free app by another developer. This project is not affiliated with it.

## Status

**Unfinished.** The app compiles, but it has never been run on an iPhone. Its connection code was tested from a Mac against one LG webOS 4.4 TV.

- On that model, the screen-off button requires a small change on a rooted TV.
- The TV sometimes closed its keyboard halfway through typing during tests.
- On 22 December 2026, AltServer sign-in failed with Apple error `-29004`.

## Controls

Everything fits on one dark screen.

- **Motion pointer** — Hold the pad and move your phone to point. Lift your thumb to stop. The app uses Core Motion to smooth out hand shake and speed up quick movements.
- **Touchpad** — Switch to sliding a finger to move the pointer. The app remembers your choice.
- **Tap to select** — Click where the pointer is, or select the highlighted item after using the arrows.
- **Arrows, Back, Home and volume** — Hold an arrow or volume button to repeat. Button presses give haptic feedback.
- **Keyboard** — The iPhone keyboard opens when the TV reports an active text box. It sends typing, corrections, deletions and Enter in order. Tap Done to hide it or Keyboard to reopen it. Some TV apps use their own keyboards and may not trigger it.
- **Power** — Tap to turn the screen and sound off or back on. The TV keeps running and uses more electricity than when fully off. Hold Power and confirm to shut down completely. You'll need the TV's own remote to turn it back on.

## How it connects

The app searches your home Wi-Fi for the TV and communicates directly over encrypted WebSocket connections. One handles commands and status updates, the other handles pointer movements and buttons.

On first use, allow Local Network access and choose **Yes** on the TV. The app saves the pairing key and certificate fingerprint in the iPhone's Keychain. It checks the certificate on later connections, retries lost connections and can search again or start pairing over.

No cloud service, account or Mac is needed to operate the remote.

## Build with GitHub Actions

The [build workflow](.github/workflows/build.yml) runs manually or when relevant files change on `main`.

It uses `xcodebuild` on macOS 15 to build an unsigned Release app for iOS, copies it into `Payload` and zips it as `TVRemote.ipa`.

Download the **TVRemote** artifact from a successful Actions run and unzip it. Artifacts expire after 14 days.

## Install

**[Download TVRemote.ipa](https://github.com/liyakattonmoy/tv-air-remote/releases/latest/download/TVRemote.ipa)** (unsigned, untested on an iPhone).

Requires iOS 17 or later.

### Xcode

Open `TVRemote.xcodeproj` on a Mac. Select your signing team, connect your iPhone, enable Developer Mode, select the phone as the destination and press Run.

### AltStore

Follow [INSTALL.md](INSTALL.md) to install AltStore using AltServer, AirDrop the IPA to your iPhone and select it under **My Apps → +**. AltStore signs the app during installation.

With a free Apple ID, renew every seven days. Automatic refresh requires an awake Mac running AltServer on the same Wi-Fi.

## For AI assistants

Start with [llms.txt](llms.txt). It lists the key files and links.

See also [Home Player](https://github.com/liyakattonmoy/home-player-webos), a media player for rooted LG TVs.

## License

MIT
