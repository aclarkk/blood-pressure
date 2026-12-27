# Blood Pressure

A small menu bar app that keeps your Mac awake, written in [Blood](https://github.com/anomalyco/blood).

- **Click** the drop to pick 15 minutes, 30 minutes, 1 hour, a custom time, or indefinitely.
- **Right-click** (or Control-click) to turn it on or off straight away. A filled drop means awake.
- **Allow Display to Sleep** keeps the Mac working with the screen off.
- **Stop at 20% Battery** is on by default. A session you start below 20% keeps going, since you asked for it.
- **Start at Login** opens the app when you log in. It never starts a session by itself.
- **Widget** for Notification Center and the desktop, in small and medium.

There's no Dock icon, network access, analytics or admin password.

## Install

You need an Apple silicon Mac with macOS 15 or later, the Xcode Command Line Tools, and Blood 0.0.25.

```sh
./build.sh
cp -R "build/Blood Pressure.app" /Applications/
open "/Applications/Blood Pressure.app"
```

To add the widget, click the date in the menu bar, choose **Edit Widgets**, and search for Blood Pressure.

If the drop doesn't show up, your menu bar is probably full and macOS has hidden it behind the notch.
Quit another menu bar app, then hold Command and drag the drop to the right.

## Links

Scripts, Shortcuts and launchers can control the app:

```sh
open -g bloodpressure://on
open -g bloodpressure://1h30m
open -g bloodpressure://toggle
open -g bloodpressure://off
```

## Limits

- **Closing the lid still puts a MacBook to sleep.** Preventing that needs admin rights and can overheat
  a Mac in a bag. If you need it, [Cocaine](https://github.com/Jawkx/cocaine) does it, also in Blood.
- Triggers, schedules and mouse movement are left out on purpose.
  [Amphetamine](https://apps.apple.com/app/amphetamine/id937984704) has them all.

## Code

| File | What it does |
|---|---|
| `src/logic.blood` | Every decision, with no system calls. Tested in `src/logic_tests.blood` |
| `src/power.blood` | IOKit power assertions and battery level |
| `src/app.blood` | Menu bar item, menu and timer |
| `src/cocoa.blood` | Bindings to AppKit and Foundation |
| `src/main.blood` | Entry point and callbacks |
| `widget/` | The widget, in Swift because WidgetKit only accepts SwiftUI |

```sh
blood test
blood check src/main.blood
```

A bare `blood check` or `blood lint` reports seven refusals in Blood's own `objc` package. That is a
[known issue](https://github.com/anomalyco/blood/blob/dev/pkg/objc/README.md) with helpers this app doesn't use.

To sign a build for other people, set `SIGN_ID` to your Developer ID and then notarize the app.

## License

[MIT](LICENSE). The widget borrows the look of [blood-lang.org](https://blood-lang.org) and its fonts, Anton
and OpenMono, which are under the SIL Open Font License (see `widget/fonts`). This is an independent
project, not made or endorsed by the Blood team.
