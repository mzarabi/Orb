<p align="center">
  <img src="Vial/Resources/Assets.xcassets/AppIcon.appiconset/icon_256x256@1x.png" width="128" height="128" alt="Vial icon">
</p>

<h1 align="center">Vial</h1>

<p align="center">
  <strong>A quiet system monitor.</strong><br>
  Two glass tubes in your menu bar show your CPU and memory, and change color when your Mac needs attention. Click them to see why.
</p>

<p align="center">macOS 26+ · Apple Silicon · Swift &amp; SwiftUI · MIT</p>

---

## How it feels

```
▯▯         two tubes: the left fills up as your CPU gets busier, the right with memory
▮▯         the liquid glides to a new level and sloshes for a moment, then rests
▯▮         orange or red, on the tube that needs you, only when something does
```

Click the tubes and a popover opens with everything on one screen: CPU and memory as two tall towers whose liquid rises to the load, each listing the apps using the most, then a network card, then temperature and free disk space. There's nothing more to click. Right-click the tubes for Settings.

## Why Vial

**Calm by default.**
Most stats apps are instrument panels: dozens of modules and walls of numbers. Vial stays monochrome and quiet like every other menu bar icon, and only takes on color when something actually needs your attention.

**Is my Mac OK?**
The CPU tube turns orange when the CPU averages above 85% over five seconds, and red when it's flat out above 97%, the memory tube when memory stays above 90% for five seconds or comes under pressure, and both when the Mac starts running hot. The popover says which, and takes you straight to the cause. You can choose how sensitive the CPU and memory ones are, and turn the heat one off.

**What's using it?**
The CPU and Memory towers list the apps using the most (five by default), with their helper processes counted as the app (all of a browser's helpers show as the browser). System processes like WindowServer are included.

**Light.**
Vial uses under 0.5% of one CPU core and under 40 MB of memory. The process list is only read while you're looking at it, temperatures only when they're on screen or the Mac is running hot, and everything pauses while the displays sleep.

**Native and private.**
Built in Swift and SwiftUI for macOS 26. Vial needs no permissions, makes no network connections and keeps its settings on your Mac.

## Get started

1. **Install** (Apple Silicon only) with Homebrew:
   ```sh
   brew install --cask mzarabi/tap/vial
   open -a Vial
   ```
   Needs macOS 26+ and [Homebrew](https://brew.sh). Update with `brew upgrade --cask`. Vial was called Orb before 0.3.0. If you have the old app, delete `/Applications/Orb.app` first. Vial copies your settings over the first time it runs, but you'll need to turn Open at login on again.

   Vial is signed with a self-signed certificate and is **not notarized by Apple**, so Apple has not checked it for malware. Installing clears the macOS quarantine flag so it can open. Install it only if you trust the source.
2. **Look at the menu bar.** The tubes are there. Click them.
3. **Make it yours** in [Settings](#settings): right-click the tubes and choose Settings.

## What it shows

| | Where it comes from | Notes |
| --- | --- | --- |
| **CPU** | Mach `host_statistics` | The tower's number |
| **Memory** | Mach `host_statistics64`, plus swap and the system's memory pressure | "Used" matches Activity Monitor |
| **Temperature** | The SMC's CPU core sensors | Average and hottest core. Falls back to macOS's thermal state if no sensors are found |
| **Network** | 64-bit interface counters | Physical interfaces only, so VPN traffic isn't counted twice |
| **Disk** | Finder's free space, IOKit for reads and writes | Decimal units, like Finder |
| **Apps** | `/bin/ps` | Only while the popover is open |

The left tube's liquid shows CPU load and the right tube's shows memory "used", which sits high on a healthy Mac, so a high memory tube alone isn't an alert. Temperature has no tube of its own, since it mostly follows CPU. Alerts change the color of the tube they're about and don't move the liquid. The tubes only redraw while a level is changing, so they cost nothing at rest.

## Settings

| Page | What's in it |
| --- | --- |
| **General** | Open at login, and how many apps the CPU and Memory towers list (3, 5 or 10). |
| **Menu Bar** | Network units (bytes or bits). Which alerts are on: busy CPU (above 75%, 85% or 95%), memory pressure and running hot. Update speed: Relaxed (5 s), Normal (2 s) or Live (1 s); with the popover open it's always every second. |
| **Appearance** | Accent color, alert colors (orange and red, or yellow and magenta), popover background (Liquid Glass, frosted or solid). |
| **About** | Version, source code, reporting an issue and the license. |

Opening Vial again from Finder or Spotlight also shows Settings. Vial has a Dock icon only while Settings is open.

## Privacy & permissions

Vial needs no permissions and makes no network connections.

- **Temperatures** come from the System Management Controller, which macOS doesn't document. Reading it needs no privileges. Vial looks for the CPU core sensors the first time it needs them, so if a future Mac names them differently, the row falls back to the thermal state rather than breaking.
- **The app list** comes from running `/bin/ps`, because an app without admin rights can't read system processes directly. It runs every 2 seconds, only while the popover is open.

## Build from source

Requirements: macOS 26+ on Apple Silicon, Xcode 26+, [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
make test       # generate the project and run unit tests
make lint       # SwiftLint, strict (brew install swiftlint)
make run        # build and launch
make install    # Release build into /Applications, then launch it
make release    # publish a GitHub release and update the Homebrew cask
make perf       # CPU and memory of the running app, against its budget
make generate   # just regenerate Vial.xcodeproj from project.yml
make clean      # delete build output and the generated project
```

- `Vial.xcodeproj` is generated, so don't commit it. Edit `project.yml` instead.
- Builds are signed ad hoc by default, so the signature changes with every build and macOS may forget Open at login. To sign with a stable certificate instead, create a gitignored `Local.mk` containing `SIGN_IDENTITY = <your certificate name>`.
- The app icon is generated by `swift scripts/make-icon.swift`. There's no Makefile target for it.

```
Vial/
  App/          entry point, AppModel (wiring), Preferences, system info
  Sampling/     the Sampler (one clock for every reading) and the reading history
  Readers/      CPU, memory, network, temperature (SMC), disk and process readers
  Metrics/      the metrics store, attention rules, number formatting, tube fill levels
  UI/
    MenuBar/    the status item, the popover's window and the AppKit-drawn menu bar image
    Popover/    the popover: two towers, the network card and the temperature and disk chips
    Settings/   the sidebar Settings window: General, Menu Bar, Appearance and About pages
VialTests/       Swift Testing tests for the readers' math, formatting, attention rules,
                process grouping, history, and live reads of this Mac
```

## License

[MIT](LICENSE) © 2026 Marcus Zarabi
