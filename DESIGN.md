# TV remote for iPhone: design

A very small remote app for the LG TV. You steer a pointer on the TV by moving the phone.

## The screen

One dark screen, no menus and no settings page.

```
┌─────────────────────┐
│  Power    Touchpad  │
│  Back        Home   │
│  Vol −       Vol +  │
│          ▲          │
│       ◀  ▼  ▶       │
│ ┌─────────────────┐ │
│ │                 │ │
│ │  Hold and move  │ │
│ │  to point       │ │
│ │                 │ │
│ │  Tap to select  │ │
│ │                 │ │
│ └─────────────────┘ │
└─────────────────────┘
```

## What each part does

- **Motion area:** hold a thumb on it and move the phone to steer. Lifting the thumb stops the pointer. It carries on from where it stopped, so there is no re-centre button.
- **Tap to select:** clicks where the pointer is. After an arrow press it selects the highlighted item instead.
- **Touchpad button:** switches the motion area to a touchpad, where sliding a finger moves the pointer and tapping still selects. Press again for motion. The app remembers the choice.
- **Keyboard:** when a text box is active on the TV, the iPhone keyboard opens by itself and typing goes to the TV. It closes when the TV's keyboard closes. Apps that draw their own on-screen keyboard may not trigger it.
- **Arrows:** up, down, left, right. Holding one repeats it.
- **Back, Home, Volume:** as on the normal remote. Holding a volume button repeats it.
- **Power:** a press turns the screen and sound off, or back on. Holding it turns the TV fully off, after asking. A full power-off can only be undone with the normal remote.
- **First run only:** one screen to connect, then a one-time approval on the TV.

## How it works

- A real iPhone app in Swift, using the phone's gyroscope (Core Motion).
- Talks straight to the TV over home Wi-Fi using LG's own remote connection. No account, no internet service, and the Mac is not needed in use.
- **Why not a full power-off:** in tests on 22 December 2026 the TV did not wake from Wi-Fi signals, with Quick Start off or on, although the signals reach it while it is on. Turning only the screen off and on worked, in under a tenth of a second each way.
- Screen off keeps the TV running, so it uses more electricity than a full power-off. The phone must be on home Wi-Fi.
- The TV's approval key is kept in the iPhone's Keychain.

## Approaches considered

1. **Real iPhone app (chosen):** smoothest motion, and a normal app on the phone. Needs Xcode, and a reinstall every 7 days with a free Apple ID.
2. **Web page on the Home Screen:** no Xcode, but motion may lag more and it needs a security certificate trusted on the phone.

## Left out on purpose

OK, mute, numbers, re-centre, app shortcuts, themes, settings.
