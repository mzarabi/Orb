<p align="center">
  <img src="Orb/Resources/Assets.xcassets/AppIcon.appiconset/icon_256x256@1x.png" width="128" height="128" alt="Orb icon">
</p>

<h1 align="center">Orb</h1>

<p align="center">
  <strong>A quiet system monitor.</strong><br>
  A glass orb in your menu bar shows when your Mac needs attention. Click it to see why.
</p>

<p align="center">macOS 26+ · Apple Silicon · Swift &amp; SwiftUI · MIT</p>

---

## How it feels

```
◒          the orb fills up as your CPU gets busier
◒  23%     or shows one number next to it: CPU, memory, temperature or network
◒ ▁▂▃▅▃    or a tiny graph of recent history
●  96%     orange or red, with a short label, only when something needs you
```

Click the orb and a popover opens with one sentence ("All good", "CPU is busy", "Running hot"), rings for CPU, memory and temperature, and tiles for network and disk. Click any of them for the details. The gear in the corner opens Settings.

## Why Orb

**Calm by default.**
Most stats apps are instrument panels: dozens of modules and walls of numbers. Orb stays monochrome and quiet like every other menu bar icon, and only takes on color when something actually needs your attention.

**Is my Mac OK?**
The orb turns orange or red when the CPU averages above 85% over ten seconds, memory comes under pressure, or the Mac starts running hot. A short label says which, and the popover's sentence takes you straight to the cause. You can turn each alert off and change how sensitive the CPU one is.

**What's using it?**
The CPU and Memory pages list the apps using the most (five by default), with their helper processes counted as the app (all of a browser's helpers show as the browser). System processes like WindowServer are included.

**Light.**
With the orb alone in the menu bar, Orb uses under 0.5% of one CPU core and under 40 MB of memory. The process list is only read while you're looking at it, temperatures only when they're on screen or the Mac is running hot, and everything pauses while the displays sleep.

**Native and private.**
Built in Swift and SwiftUI for macOS 26. Orb needs no permissions, makes no network connections and keeps its settings on your Mac.

## Get started

1. **Install** (Apple Silicon only) with Homebrew:
   ```sh
   brew install --cask mzarabi/tap/orb
   open -a Orb
   ```
   Needs macOS 26+ and [Homebrew](https://brew.sh). Update with `brew upgrade --cask`. If you built Orb from source before, delete `/Applications/Orb.app` first.

   Orb is signed with a self-signed certificate and is **not notarized by Apple**, so Apple has not checked it for malware. Installing clears the macOS quarantine flag so it can open. Install it only if you trust the source.
2. **Look at the menu bar.** The orb is there. Click it.
3. **Make it yours** in [Settings](#settings): click the gear in the popover, or right-click the orb.

## What it shows

| | Where it comes from | Notes |
| --- | --- | --- |
| **CPU** | Mach `host_statistics` | Split into user and system on its page |
| **Memory** | Mach `host_statistics64`, plus swap and the system's memory pressure | "Used" matches Activity Monitor |
| **Temperature** | The SMC's CPU core sensors | Average and hottest core. Falls back to macOS's thermal state if no sensors are found |
| **Network** | 64-bit interface counters | Physical interfaces only, so VPN traffic isn't counted twice |
| **Disk** | Finder's free space, IOKit for reads and writes | Decimal units, like Finder |
| **Apps** | `/bin/ps` | Only while the CPU or Memory page is open |

The orb's fill shows CPU load, and it fills completely during any alert. Memory and temperature don't drive the level, since memory "used" sits high on a healthy Mac and temperature mostly follows CPU.

## Settings

| Page | What's in it |
| --- | --- |
| **General** | Open at login, and how many apps the CPU and Memory pages list (3, 5 or 10). |
| **Menu Bar** | What the menu bar shows (orb only, orb and number, or orb and graph) and which metric (CPU, memory, temperature or network). Network units (bytes or bits). Which alerts are on: busy CPU (above 75%, 85% or 95%), memory pressure and running hot. Update speed: Relaxed (5 s), Normal (2 s) or Live (1 s); with the popover open it's always every second. |
| **Appearance** | Accent color, alert colors (orange and red, or yellow and magenta), popover background (glass, frosted or solid) and glass tint. |
| **About** | Version, source code, reporting an issue and the license. |

Opening Orb again from Finder or Spotlight also shows Settings. Orb has a Dock icon only while Settings is open.

## Privacy & permissions

Orb needs no permissions and makes no network connections.

- **Temperatures** come from the System Management Controller, which macOS doesn't document. Reading it needs no privileges. Orb looks for the CPU core sensors the first time it needs them, so if a future Mac names them differently, the row falls back to the thermal state rather than breaking.
- **The app list** comes from running `/bin/ps`, because an app without admin rights can't read system processes directly. It runs every 2 seconds, only while a CPU or Memory page is open.

## Build from source

Requirements: macOS 26+ on Apple Silicon, Xcode 26+, [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
make test       # generate the project and run unit tests
make lint       # SwiftLint, strict (brew install swiftlint)
make run        # build and launch
make install    # Release build into /Applications, then launch it
make release    # publish a GitHub release and update the Homebrew cask
make perf       # CPU and memory of the running app, against its budget
make generate   # just regenerate Orb.xcodeproj from project.yml
make clean      # delete build output and the generated project
```

- `Orb.xcodeproj` is generated, so don't commit it. Edit `project.yml` instead.
- Builds are signed ad hoc by default, so the signature changes with every build and macOS may forget Open at login. To sign with a stable certificate instead, create a gitignored `Local.mk` containing `SIGN_IDENTITY = <your certificate name>`.
- The app icon is generated by `swift scripts/make-icon.swift`. There's no Makefile target for it.

```
Orb/
  App/          entry point, AppModel (wiring), Preferences, system info
  Sampling/     the Sampler (one clock for every reading) and the reading history
  Readers/      CPU, memory, network, temperature (SMC), disk and process readers
  Metrics/      the metrics store, attention rules, number formatting, orb fill levels
  UI/
    MenuBar/    the status item, the popover's window and the AppKit-drawn menu bar image
    Popover/    the overview (status, rings, tiles) and the detail pages
    Settings/   the sidebar Settings window: General, Menu Bar, Appearance and About pages
OrbTests/       Swift Testing tests for the readers' math, formatting, attention rules,
                process grouping, history, and live reads of this Mac
```

## License

[MIT](LICENSE) © 2026 Marcus Zarabi
