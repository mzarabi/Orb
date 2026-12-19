<p align="center">
  <img src="Orb/Resources/Assets.xcassets/AppIcon.appiconset/icon_256x256@1x.png" width="128" height="128" alt="Orb icon">
</p>

<h1 align="center">Orb</h1>

<p align="center">
  <strong>A quiet system monitor for your menu bar.</strong><br>
  One glass orb tells you whether your Mac is OK. Click it when you want to know why.
</p>

<p align="center">macOS 26+ · Apple Silicon · Swift &amp; SwiftUI · MIT</p>

---

## How it feels

```
◒          the orb fills up as your CPU gets busier
◒  23%     or shows one number next to it: CPU, memory, temperature or network
◒ ▁▂▃▅▃    or a tiny graph of the last minute
●  96%     orange or red, with a short label, only when something needs you
```

Click the orb and a popover opens with one sentence ("All good", "CPU is busy", "Running hot"), rings for CPU, memory and temperature, and tiles for network and disk. Click any of them for the details.

## Why Orb

**Calm by default.**
Most stats apps are instrument panels: dozens of modules and walls of numbers. Orb stays monochrome and quiet like every other menu bar icon, and only takes on color when something actually needs your attention.

**Is my Mac OK?**
The orb turns orange or red when the CPU stays above 85% for ten seconds (adjustable), memory comes under pressure, or the Mac starts running hot. A short label says which, and the popover's sentence takes you straight to the cause.

**What's using it?**
The CPU and Memory pages list the five apps using the most, with their helper processes counted as the app (all of a browser's helpers show as the browser). System processes like WindowServer are included.

**Light.**
Orb uses about 0.1% CPU and 13 MB of memory with the orb alone in the menu bar. Expensive readings, like temperatures and the process list, only happen while you're looking at them, and everything pauses while the displays sleep.

**Native and private.**
Built in Swift and SwiftUI for macOS 26. Orb needs no permissions, makes no network connections and keeps its settings on your Mac.

## Get started

1. **Install.** Build from source; you need Xcode 26 and XcodeGen:
   ```sh
   brew install xcodegen
   git clone https://github.com/mzarabi/Orb.git && cd Orb
   make install          # builds a Release copy into /Applications and launches it
   ```
2. **Look at the menu bar.** The orb is there. Click it.
3. **Make it yours** in Settings (right-click the menu bar item): what the menu bar shows, how often it updates, bytes or bits for network speeds, which alerts are on and how sensitive the CPU one is, how many apps the CPU and Memory pages list, whether Orb opens at login, and in Appearance, the accent and alert colors and the popover background.

## What it shows

| | Where it comes from | Notes |
| --- | --- | --- |
| **CPU** | Mach `host_statistics` | Split into user and system on its page |
| **Memory** | Mach `host_statistics64`, plus swap and the system's memory pressure | "Used" matches Activity Monitor |
| **Temperature** | The SMC's CPU core sensors | Average and hottest core. Falls back to macOS's thermal state if no sensors are found |
| **Network** | 64-bit interface counters | Physical interfaces only, so VPN traffic isn't counted twice |
| **Disk** | Finder's free space, IOKit for reads and writes | Decimal units, like Finder |
| **Apps** | `/bin/ps` | Only while the CPU or Memory page is open |

The orb's fill is always CPU load. Memory pressure and heat reach it through the warning color instead, since memory "used" sits high on a healthy Mac and temperature mostly follows CPU.

## Settings

| Page | What's in it |
| --- | --- |
| **General** | Open at login. |
| **Menu Bar** | What the menu bar shows (orb only, orb and number, or orb and graph), which metric (CPU, memory, temperature or network), and update speed: Relaxed (5 s), Normal (2 s) or Live (1 s). The popover always updates every second. |
| **About** | Version, source code, reporting an issue and the license. |

That's all of them. The warning thresholds are fixed on purpose. Launching Orb again from Finder or Spotlight opens Settings, and its Dock icon shows only while Settings is open.

## Privacy & permissions

Orb needs no permissions and makes no network connections.

- **Temperatures** come from the System Management Controller, which macOS doesn't document. Reading it needs no privileges. Orb finds the CPU core sensors when it starts, so if a future Mac names them differently, the row falls back to the thermal state rather than breaking.
- **The app list** comes from running `/bin/ps`, because an app without admin rights can't read system processes directly. It runs every 2 seconds, only while a CPU or Memory page is open.

## Build from source

Requirements: macOS 26+ on Apple Silicon, Xcode 26+, [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
make test       # generate the project and run unit tests
make lint       # SwiftLint, strict (brew install swiftlint)
make run        # build and launch
make install    # Release build into /Applications, then launch it
make perf       # CPU and memory of the running app, against its budget
make generate   # just regenerate Orb.xcodeproj from project.yml
```

- `Orb.xcodeproj` is generated, so don't commit it. Edit `project.yml` instead.
- Builds are signed ad hoc by default. To sign with a stable certificate instead, create a gitignored `Local.mk` containing `SIGN_IDENTITY = <your certificate name>`.
- The app icon is generated by `swift scripts/make-icon.swift`. There's no Makefile target for it.

```
Orb/
  App/          entry point, AppModel (wiring), Preferences, system info
  Sampling/     the Sampler (one clock for every reading) and RingBuffer
  Readers/      CPU, memory, network, temperature (SMC), disk and process readers
  Metrics/      the metrics store, attention rules, number formatting, orb fill levels
  UI/
    MenuBar/    the status item and the AppKit-drawn menu bar image
    Popover/    the overview (status, rings, tiles) and the detail pages
    Settings/   the sidebar Settings window: General, Menu Bar and About pages
OrbTests/       Swift Testing tests for the readers' math, formatting, attention rules,
                process grouping, and live reads of this Mac
```

## License

[MIT](LICENSE) © 2026 Marcus Zarabi
