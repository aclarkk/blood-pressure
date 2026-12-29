<div align="center">

<img src="assets/widget.png" alt="The Blood Pressure widget: awake until 11:10 AM, with the 1 hour button lit red among 15 minutes, 30 minutes, indefinitely and turn off" width="560">

# Blood Pressure

**A stupidly simple way to keep your Mac awake.**

[Get started](#get-started) · [Scripts and agents](#scripts-and-agents) · [Limits](#limits) · [Code](#code)

</div>

Your Mac wants to sleep. Your build isn't done. Click the drop.

<div align="center">
<img src="assets/panel.png" alt="The Blood Pressure panel. Awake: a red heartbeat trace and the 1 hour button lit. Off: a grey flatline." width="560">
</div>

Blood Pressure is a menu bar app and a widget, written in [Blood](https://github.com/anomalyco/blood).
It's under 1 MB. No Dock icon, no account, no analytics, no network code at all.

> [!WARNING]
> **Blood is early pre-alpha, and this is a v0.1 built on it.** Closing the lid still puts a MacBook to sleep.

- **Pick a time.** 15 minutes, 30 minutes, 1 hour, or indefinitely. It lights up red. Click it again to stop.
- **Check the pulse.** Awake has a heartbeat. Off is a flatline.
- **Or don't open it.** Right-click the drop to turn it on or off. Filled means awake.
- **Let the screen sleep.** The Mac keeps working in the dark.
- **Won't bleed you dry.** It stops at 20% battery. Start it below 20% and it keeps going, because you asked.
- **Starts at login** if you want. It never turns itself on.
- **Does nothing while it waits.** No polling: macOS says when the battery changes or the time is up.
- **Lets go when it dies.** macOS drops the hold the moment the app exits, even after a crash.

## Get started

You need an Apple silicon Mac on macOS 15 or later.

### Download the beta

1. Get the zip from [Releases](https://github.com/aclarkk/blood-pressure/releases) and unzip it.
2. Drag **Blood Pressure** to Applications.
3. Open it. macOS will block it, because the beta isn't notarized by Apple.
4. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**.

Or skip steps 3 and 4 by clearing the download flag yourself:

```sh
xattr -dr com.apple.quarantine "/Applications/Blood Pressure.app"
open "/Applications/Blood Pressure.app"
```

Don't trust a stranger's binary? Good. Read the code and build it.

### Build it

You also need the Xcode Command Line Tools. Install Blood 0.0.25:

```sh
curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh &&
  sh install.sh --version 0.0.25
```

Then build the app. It takes a few seconds.

```sh
git clone https://github.com/aclarkk/blood-pressure && cd blood-pressure
./build.sh
cp -R "build/Blood Pressure.app" /Applications/
open "/Applications/Blood Pressure.app"
```

### Then

**For the widget,** click the date in the menu bar, choose **Edit Widgets**, and search for Blood Pressure.
The time you picked is lit red. Click it again to turn it off, or click another to start over with that one.

**No drop?** Your menu bar is full and macOS hid it behind the notch. Quit another menu bar app, then hold
Command and drag the drop to the right.

## Scripts and agents

The app comes with a command, `pressure`. Put it on your PATH once:

```sh
sudo mkdir -p /usr/local/bin
sudo ln -s "/Applications/Blood Pressure.app/Contents/Helpers/pressure" /usr/local/bin/pressure
```

**Downloaded the beta?** Clear its download flag with the `xattr` line in [Get started](#download-the-beta) *before* you
open the app for the first time. macOS blocks the command otherwise, and **Open Anyway** may only cover the app.
If you've already opened it, put a fresh copy in Applications and clear that one.

Then keep the Mac up for exactly as long as a job takes:

```sh
pressure run make everything      # until it exits, and exits as it did
pressure while 4821               # until that process exits
pressure status --json            # is it on, until when and for which jobs
pressure on 1h                    # same as the button
pressure off                      # everything, jobs included
```

- **Nothing to turn off.** macOS tells the app when a job exits, even if it crashed or was killed.
- **Jobs stack.** The Mac can sleep once the last one is done. A job ending never ends your session.
- **You can see who's keeping it up.** The panel says "for make".
- **You still win.** TURN OFF ends the jobs' hold too, and so does 20% battery. The jobs keep running.

For an agent, one line in its instructions is enough:

> Run anything slow with `pressure run <command>`, so the Mac doesn't sleep halfway. See `pressure --help`.

### Links

Every widget button sends the app a link. Shortcuts and launchers can send the same ones.

```sh
open -g bloodpressure://on        # until you stop it
open -g bloodpressure://1h30m     # or 45m, or 2h
open -g bloodpressure://toggle
open -g bloodpressure://off
open -g bloodpressure://while/4821
```

## Limits

- **The lid wins.** Staying awake with it closed needs admin rights, and cooks a Mac in a bag.
  [Cocaine](https://github.com/Jawkx/cocaine) does it, also in Blood.
- **No triggers, no schedules, no fake mouse movement.**
  [Amphetamine](https://apps.apple.com/app/amphetamine/id937984704) has all of that, and it's free.
- **Not notarized yet.** macOS blocks the download until you allow it. The widget hasn't been tried on many Macs,
  so [tell us](https://github.com/aclarkk/blood-pressure/issues) if it doesn't show up.

## Security

- The app never asks for a password and runs no other programs. `pressure` runs `open`, and the command you give it.
- It stores two settings, the current session and the process ids of its jobs in its own preferences. Nothing leaves your Mac.
- The widget is sandboxed. It can read those preferences and can't write them.
- Any app or web page can open a `bloodpressure://` link. The worst one can do is start a session, or stop
  one along with its jobs' hold.

## Code

Every decision is a plain function with no system calls, so the tests need no Mac APIs and no waiting:

```rust
test "a battery dropping to the limit ends the session and says why" {
    let m = Model {}
    m.start(.Forever)
    m.tick(0, draining(21))
    assert m.is_on()
    m.tick(30, draining(20))
    assert m.session == .Off && m.note == .LowBattery
}
```

| File | What it does |
|---|---|
| [`src/logic.blood`](src/logic.blood) | Every decision. Tested in [`logic_tests.blood`](src/logic_tests.blood) |
| [`src/power.blood`](src/power.blood) | IOKit power assertions and battery level |
| [`src/app.blood`](src/app.blood) | The drop, the session and the timer |
| [`src/jobs.blood`](src/jobs.blood) | Hears from macOS when a job exits |
| [`src/command.blood`](src/command.blood) | The `pressure` command |
| [`src/ask.blood`](src/ask.blood) | What its arguments mean and what it answers. Tested in [`ask_tests.blood`](src/ask_tests.blood) |
| [`src/panel.blood`](src/panel.blood) | What the panel shows and where. Tested in [`panel_tests.blood`](src/panel_tests.blood) |
| [`src/paint.blood`](src/paint.blood) | Draws the panel with Core Graphics |
| [`src/window.blood`](src/window.blood) | The panel's window, made when you open it and freed when you close it |
| [`src/preview.blood`](src/preview.blood) | Renders the panel to a PNG |
| [`src/cocoa.blood`](src/cocoa.blood) | AppKit, called straight from Blood |
| [`src/main.blood`](src/main.blood) | The way in, and the C functions macOS calls |
| [`widget/`](widget) | Swift. WidgetKit takes nothing else. Change `Press.swift` and you run `metadata.sh`, which needs full Xcode |

```sh
blood test
blood check src/main.blood
```

Name the file for `blood check`. On its own it also reports seven refusals in Blood's `objc` package, a
[known issue](https://github.com/anomalyco/blood/blob/dev/pkg/objc/README.md) in helpers this app doesn't use.

To sign a build for other people, set `SIGN_ID` to your Developer ID, then notarize the app.

## License

[MIT](LICENSE). The widget's fonts, Anton and OpenMono, are under the
[SIL Open Font License](widget/fonts). The look is borrowed from [blood-lang.org](https://blood-lang.org)
with love. This is an independent project, not made or endorsed by the Blood team.
