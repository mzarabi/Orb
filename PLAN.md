# Orb: plan

> A quiet system monitor for the Mac menu bar. It shows the few numbers you actually look at, beautifully, and nothing else.

Name: **Orb**. The app icon is a glass sphere partly filled with liquid, and the menu bar glyph is the same orb, filling up as load rises (see §4.1 and §4.5).

---

## 1. Thesis

iStat Menus and exelban/stats are powerful, but they're built like instrument panels: dozens of modules, per-core walls of numbers, every sensor the SMC exposes, settings windows with hundreds of switches. They answer "what is every metric?" Orb answers **"is my Mac OK, and if not, why?"**

Design principles, in priority order:

1. **Calm by default.** Most of the time Orb should look like nothing is happening, because nothing is. Show detail only when something needs attention or when you ask for it.
2. **One glance, one answer.** The menu bar item shows a single, legible signal. The popover answers the follow-up ("what's using it?"): an overview you take in at a glance, and one click for the detail.
3. **Opinionated over configurable.** Good defaults, plus a Settings window small enough to see at once. Each new setting has to justify its existence.
4. **Native and light.** SwiftUI with Liquid Glass on macOS 26, system typography, SF Symbols. A stats app that uses noticeable CPU defeats its own purpose (see §7).

## 2. Non-goals

These are deliberately out, so "minimal" means something:

- **Fan control and any SMC writes.** Risky, needs a privileged helper, and it's a different product.
- **Per-core grids, per-sensor lists, raw sensor dumps.** One CPU number and one temperature at most.
- **A dozen menu bar items.** Orb has one item, with an optional second for those who want it.
- **Charts with axes, legends and gridlines.** Sparklines only.
- **Intel Macs.** Orb targets Apple Silicon only. That removes the whole Intel SMC sensor path and halves the testing.
- **Mac App Store.** The readers need unsandboxed IOKit access, the same as LeadKey (see §9).
- **Remote or other machines, logging to disk, exporting data, a plugin system.**

## 3. Scope by milestone

| Milestone | Metrics and features | Definition of done |
|---|---|---|
| **M0: Skeleton** | Menu bar item, empty popover, Settings window, launch at login | `make run` shows the item and the popover opens and closes |
| **M1: MVP** | CPU %, memory pressure and used, network ↑↓ | Daily-drivable on my own Mac for a week, meeting the §7 budget |
| **M2: Signals** | Disk free and activity, SoC temperature (a single number), the "attention" state | The menu bar changes only when something needs attention |
| **M3: Why** | Top 3 processes for CPU and memory in the popover, with a click-through to Activity Monitor | You can answer "what's using it?" without leaving the popover |
| **M4: Icon** | The app icon: a glass orb with blue liquid, drawn by `scripts/make-icon.swift` | Done |

**Dropped after M3:** GPU %, notifications and a desktop widget. They don't add enough to justify the extra surface. The attention state in the menu bar already covers what notifications would have said.

Possibly later, but not committed: power draw in watts, and a layered Liquid Glass version of the icon made in Icon Composer.

**Battery is out of scope.** macOS already shows it, and people who want more detail use a dedicated battery app (AlDente, coconutBattery and so on). Orb won't compete with them.

## 4. Design

### 4.1 Menu bar

One item and three display modes, chosen in Settings:

```
Glyph      ◒                     the orb, whose liquid level shows CPU load
Number     ◒ 23%                 one chosen metric (CPU, memory, network or temperature)
Spark      ◒ ▁▂▂▃▅▃▂             a tiny 60-second sparkline of the chosen metric
```

Rules:
- **No jitter.** Use `.monospacedDigit()`, a fixed width per mode, and round to whole numbers. Network uses fixed-width compact units (`1.2M`, `340K`) so the item never resizes.
- **What the orb measures.** The liquid level is CPU load only. Memory "used" sits at 60–90% on a healthy Mac and temperature mostly follows CPU, so blending them would keep the orb looking full. Memory pressure and heat still reach the orb through the attention color. Network and disk never affect it. (Confirmed after M3: keep CPU only.)
- **The orb glyph.** A 16 pt template image: a 1.5 pt ring with a liquid fill clipped inside it and a slight wave on its surface. Small fill differences are hard to see at this size, so the level snaps to a few steps (empty, ¼, ½, ¾, full) instead of moving continuously, and an idle Mac always shows a thin sliver rather than an empty ring.
- **Attention state.** When something crosses a threshold (CPU over 85% sustained for 10 s, memory pressure *warning* or worse, temperature at *serious*), the orb turns orange (warning) or red (critical) and a short label says why (`96%`, `Mem`, or the temperature), for as long as the condition lasts. CPU uses hysteresis: it starts at an 85% average over 10 s and clears below 75%. The thermal state *fair* is normal under load and doesn't count. Otherwise the item stays monochrome and template-rendered like every system icon.
- **Smoothing.** Show a short moving average, not raw samples, so the number doesn't flicker.

### 4.2 Popover

Two levels, fixed width (320 pt). Redesigned twice after M2: five rows that each had a graph felt cluttered, and the plain list that replaced them felt too bare. The overview now leads with how the Mac is doing.

```
Overview                                Detail (grows out of the clicked ring)
┌───────────────────────────────────┐   ┌───────────────────────────────────┐
│  (◒)  All good                    │   │  ‹ CPU                  11 cores  │
│       MacBook Pro · up 3d 4h      │   │   ╭────╮   ● User          15%    │
│                                   │   │   │23% │   ● System         8%    │
│   ╭───╮     ╭───╮     ╭───╮       │   │   ╰────╯   ○ Idle          77%    │
│   │23%│     │61%│     │48°│       │   │  ╭ Recent ─────────── last 5 min ╮│
│   ╰───╯     ╰───╯     ╰───╯       │   │  ╰ ▁▂▂▃▅▃▂▁▂▃▅▆▅▃▂▁▂▃▂▁▂▃▂▁▂▃▅▆ ╯│
│    CPU     Memory     Temp        │   │  ╭ Using the most ──────────────╮│
│                                   │   │  │ ▣ Xcode   ━━━━━━━━━━     6%  ││
│  ╭ Network ────╮ ╭ Disk ───────╮  │   │  │ ▣ Safari  ━━━            2%  ││
│  ╰ ↓1.2M ▁▃▂▅ ╯ ╰ 412 GB ▓▓▓░ ╯  │   │  ╰ Open Activity Monitor ───────╯│
│                           ⚙︎  ⏻   │   └───────────────────────────────────┘
└───────────────────────────────────┘
```

- **Status.** A large glass orb filled to the current CPU load, and one sentence: "All good", or what needs attention ("CPU is busy", "Memory is tight", "Running hot"). When something's wrong the orb, the sentence and the matching ring take the attention color, and the sentence opens the page that explains it.
- **Rings** for CPU, memory and temperature (30–100 °C, or the thermal state without sensors). **Tiles** for network (with the last minute as a soft graph) and disk (with a bar showing how full it is).
- Every ring and tile opens its detail page, in the overview's visual language:
  - **Header:** "‹ CPU" as the back button, with one fact on the right (cores, total memory, disk size).
  - **Hero:** a large ring split into colored segments, with a key beside it: CPU user/system/idle; Memory app/wired/compressed plus swap and pressure; Temperature average with the hottest core and thermal state; Disk used/free. Network shows two tiles instead, Download and Upload.
  - **Graph card:** the history Orb has, stretched to fill the card, labeled with what it covers ("last 45 s", "last 5 min"). Disk shows the current read and write speeds there instead.
  - **Using the most** (CPU and Memory): the five apps, each with its icon and a bar relative to the top one, and a link to Activity Monitor.
  - The left arrow key goes back. No hover hints, by choice.
- **Changing pages.** The clicked ring grows into the page's ring, or the clicked tile into its graph card (`matchedGeometryEffect`). The old page leaves at once and the new one fades in, and the card's height follows on the same spring. The process list always keeps five rows, with placeholders while it loads, so the card doesn't jump when the first `ps` run lands.

### 4.3 Visual language

- **Type.** SF Pro: values in `.title3` with monospaced digits, labels in `.callout` secondary. Two weights at most.
- **Color.** Monochrome by default, plus one accent (the system accent color) for sparklines. Semantic colors appear only in the attention state: amber for warning, red for critical. No rainbow per-metric colors.
- **Material.** A Liquid Glass card (`.glassEffect`) on macOS 26, following the system light/dark appearance and Increase Contrast and Reduce Transparency.
- **Motion.** Values cross-fade (`.contentTransition(.numericText())`). Sparklines don't animate their shift, which would be distracting at 1 Hz. Reduce Motion is respected.
- **Accessibility.** Every row has a VoiceOver label ("CPU, 23 percent"). The attention state never relies on color alone; it also uses the glyph's shape.

### 4.4 Settings

The same sidebar Settings window as LeadKey and CmdTabby (the shared components are copied from CmdTabby): colored page icons, search, and grouped sections of rows. A Dock icon shows only while it's open.

- **General:** Open at login.
- **Menu Bar:** what it shows (orb only, with a number, or with a graph), which metric, and update speed: Relaxed (5 s), Normal (2 s) or Live (1 s).
- **About:** version, GitHub, report an issue, MIT license.

That's the whole list. Thresholds are fixed and tuned by hand, not configurable.

### 4.5 App icon

A glass sphere on a pale blue-grey squircle, with blue liquid inside and a white specular highlight, drawn in code by `scripts/make-icon.swift` into the asset catalog. A layered Liquid Glass version (Icon Composer, so macOS can render dark and tinted variants) is a possible later step. The menu bar glyph is the same orb drawn as a line, so the two read as one brand.

## 5. Data sources

Everything in M1 uses public, documented APIs. Anything private is isolated behind a reader so it can fail on its own without taking the app down.

| Metric | Source | API status | Notes |
|---|---|---|---|
| CPU % | `host_statistics(HOST_CPU_LOAD_INFO)`, tick deltas between samples | Public (Mach) | Already aggregated across cores, so there's no per-core array to allocate and free. Report one number, split into user and system in the expanded row. |
| Memory | `host_statistics64(HOST_VM_INFO64)` plus `sysctl kern.memorystatus_level` / `DISPATCH_SOURCE_TYPE_MEMORYPRESSURE` | Public | Show *pressure* as the primary signal, since "used" is misleading on macOS. Use `vm.swapusage` for swap. |
| Network | `sysctl` `NET_RT_IFLIST2` → `if_msghdr2.ifm_data` (`if_data64`) | Public | Don't use `getifaddrs`, whose `if_data` counters are 32-bit and wrap at 4 GB. Sum the physical interfaces and skip loopback and tunnels (`utun*`, `awdl*`, `llw*`). |
| Battery (not planned) | `IOPSCopyPowerSourcesInfo` + `IOPSNotificationCreateRunLoopSource` | Public | Left out: most people who care already run a dedicated battery app. Event-driven if it's ever added. |
| Disk | `URLResourceValues.volumeAvailableCapacityForImportantUsage`; activity from IOKit `IOBlockStorageDriver` statistics | Public | Use "important usage" capacity to match what Finder shows. |
| Temperature | `ProcessInfo.thermalState` (public) as the *signal*; the actual °C from SMC keys via the `AppleSMC` user client | °C is **private** | thermalState alone drives the attention state. The °C reader finds the core sensors once at startup (`Tp*`, `Te*` and `Tf0*` keys of type `flt `, read between 10 and 110 °C) and reports their average and hottest. See the note below. |
| GPU % | IORegistry `IOAccelerator` → `PerformanceStatistics["Device Utilization %"]` | Undocumented but stable | M4. |
| Top processes | `/bin/ps -A -ww -o pid,%cpu,rss,comm` | Public (a system tool) | Checked at M3: `proc_pid_rusage` fails with `EPERM` for all 183 root processes and for system users' processes such as WindowServer, which are often the culprits. `ps` is setuid root and sees them all. One run costs about 30 ms, so it runs every 2 s and only while the CPU or Memory page is open. Helpers are summed into their outermost `.app`, and CPU is shown as a share of the whole machine so it matches the CPU figure. `ps`'s `%cpu` is a decaying average rather than an instant reading. kernel_task (pid 0) isn't listed by `ps` at all. |
| Power draw (later) | `IOReport` energy channels | **Private** | Not committed. |

**Before writing any private-API reader, read how exelban/stats (MIT) does it.** It's the reference for the Apple Silicon temperature sensors and the GPU readers. Credit it in the README for anything adapted.

**Temperature, as measured on an M3 Pro (M2 milestone).** Stats reads CPU temperature from per-chip lists of SMC keys and, optionally, HID sensors named `pACC/eACC MTR`. On this M3 Pro, the HID service exposes no such sensors, only `PMU tdie*`, which rose just 2 °C under full load on all cores, so they don't track the CPU. The SMC `Tp*` (performance) and `Te*` (efficiency) keys did: an average of 49 → 65 °C and a hottest of 76 °C. Several `Tf*` keys return fixed values (for example 73.6 °C) and are left out. Rather than keep per-chip key lists, Orb discovers keys by prefix at startup. It needs checking on M1, M2 and M4 machines.

## 6. Architecture

```
Orb/
  App/          OrbApp (MenuBarExtra), AppDelegate, AppModel, Preferences
  Sampling/     Sampler (the clock), RingBuffer, Smoothing
  Readers/      CPUReader, MemoryReader, NetworkReader, …
  Metrics/      Metric model types, attention rules (pure functions)
  UI/
    MenuBar/    label views for each display mode
    Popover/    rows, sparkline, expanded row, process list
    Settings/
  Resources/
OrbTests/       reader parsing, ring buffer, attention rules, formatting
```

- **Readers behind a protocol.** `protocol MetricReader: Sendable { func read() throws -> Sample }`. Each reader is stateless or owns its own previous-sample state for deltas. Tests use fake readers, and the delta and wraparound math is tested with recorded raw values.
- **One sampler, not a timer per metric.** A single `Sampler` task ticks at the current rate and fans out to the readers that are *needed right now*:
  - Popover closed: only the menu bar metric and attention signals, every 2 s (or 5 s in Relaxed).
  - Popover open: all visible rows at 1 s, plus top processes.
  - Screen locked or display asleep: paused.
- **The popover is a borderless panel, not `NSPopover`.** NSPopover can't animate a size change (the window jumps to the new height), and resizing it frame by frame is jittery, because its frame, arrow and shadow are redrawn on every step. So `OrbPanel` is a transparent window that never resizes during an animation: it grows at once before a taller page and shrinks after the card has finished. The SwiftUI view draws the glass card and animates its height. It closes when it loses focus, on Esc, or on a second click on the item.
- **Menu bar item: `NSStatusItem` + `NSPopover`, not `MenuBarExtra`.** `MenuBarExtra` labels are flattened to a plain image or text, so the sparkline, fixed width and colored attention glyph in §4.1 won't survive. It also gives no clean "popover is open" signal for the sampler. The M0 skeleton still uses `MenuBarExtra`; switching to `NSStatusItem` (with the label drawn by SwiftUI through `ImageRenderer` or an `NSHostingView`) is the first M1 task.
- **Concurrency.** Default `MainActor` isolation (as in LeadKey). Readers run on a background task and publish `Sendable` value snapshots to an `@Observable` model on the main actor. Use no locks in UI code.
- **History.** A fixed-size `RingBuffer<Double>` per metric: 60 samples for sparklines and 300 for the expanded row. Nothing is written to disk.
- **Formatting.** A single place for all number and unit formatting (`Format.bytesPerSecond`, `Format.percent`), unit-tested, because jitter-free formatting is a design requirement.
- **Attention rules** are pure functions `(history) -> Attention?`, with hysteresis so the state doesn't flap, and are unit-tested.

## 7. Performance budget

These are acceptance criteria for M1, not aspirations:

- **CPU, idle with the popover closed:** under 0.3% average over 60 s (`top -l 60 -s 1 -pid <pid>`).
- **CPU, popover open at 1 s:** under 2%.
- **Memory:** under 40 MB resident.
- **Energy:** "Low" in Activity Monitor's Energy tab; no App Nap opt-out unless measured to be needed.
- **Wakeups:** at most one timer, and it uses `tolerance` so the system can coalesce it.

`make perf` measures the running app: the CPU time it actually used over a minute (from `ps`, because `top`'s sampled percentages over-report a mostly idle process) and its memory footprint.

**Measured at M1** (release build, Normal speed, popover closed):

| Menu bar mode | CPU | Memory |
|---|---|---|
| Orb only (default) | 0.12% | 20 MB |
| Orb and number | 0.43% | 20 MB |
| Orb and graph | 0.63% | 20 MB |
| Orb and temperature (M2) | 0.27% | 13 MB |

With only the menu bar showing, temperature is read at most every 6 s, and disk not at all. With the popover open, temperature is read every 2 s and free disk space every 30 s, because those two readers are the expensive ones (about 9 ms and 5 ms per read on an M3 Pro; the others take well under 1 ms). That puts the readers at roughly 0.5% CPU with the popover open. The popover's own drawing hasn't been measured yet.

Orb only meets the budget. The other two modes change the image on almost every sample, and most of that cost is AppKit updating the status item, not Orb's own work. Two fixes have already been made: drawing with AppKit instead of SwiftUI's `ImageRenderer` (which cost a GPU pass and leaked memory) and giving the item a fixed length. Still to try: update the number only when its rounded value changes by at least 2 points, and test whether drawing into a subview avoids the status item's per-update work. Not measured yet: the popover open at 1 s.

## 8. Tooling and conventions (same as LeadKey)

- xcodegen `project.yml`, macOS 26 deployment target, Swift 6, `SWIFT_DEFAULT_ACTOR_ISOLATION: MainActor`, `LSUIElement`.
- Bundle ID `dev.zarabi.Orb`, MIT license.
- `make generate | build | test | lint | run | install | clean`; `Local.mk` (gitignored) sets `SIGN_IDENTITY`.
- SwiftLint with the same config; `os.Logger` instead of `print`.
- No third-party dependencies for M1. Swift Charts can draw the sparklines; otherwise a hand-drawn `Path` is fine, and probably cheaper.

## 9. Distribution

Same setup as LeadKey and CmdTabby:

- **Build from source.** `git clone`, then `make install` builds a Release copy into /Applications. There's no Apple Developer account, so no Developer ID signing, notarization or downloadable releases. A build made on your own Mac isn't quarantined, so Gatekeeper doesn't block it.
- Signed ad hoc by default, or with a stable certificate named in a gitignored `Local.mk`.
- Unsandboxed. Not in the Mac App Store.
- Launch at login via `SMAppService.mainApp`.
- MIT license. No telemetry and no network access at all, so no update checks: `git pull && make install` updates it.

## 10. Risks

| Risk | Mitigation |
|---|---|
| Private sensor APIs change in a macOS update | Isolate them in their own readers; failure hides the row instead of crashing; the attention state relies on the public `thermalState` |
| Sensor names differ between M-series generations | Discover SMC keys by prefix instead of hard-coding names, and drop implausible readings. A live test (`LiveM2ReaderTests`) fails if no sensors are found; run it on every chip available |
| Counter wraparound and resets (sleep, interface changes) | 64-bit counters; treat negative deltas as a reset and skip that sample |
| The app itself shows up in CPU usage | The §7 budget, and `make perf` |
| Top processes miss root-owned processes | Resolved: read `ps`, which is setuid root (§5). If Apple ever restricts it, fall back to `proc_pid_rusage` and label the list "Your apps" |
| Scope creep toward "just one more metric" | §2 non-goals; a new metric needs a line in the overview that earns its place |

## 11. Next steps

1. Name picked: Orb.
2. M0: the skeleton is set up. `make run` shows a menu bar item with an empty popover.
3. M1, in this order: switch to `NSStatusItem` + `NSPopover` → `RingBuffer` + `Sampler` → CPU → memory → network → menu bar modes → popover rows → Settings → performance pass.
