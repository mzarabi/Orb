<p align="center">
  <img src="Orb/Resources/Assets.xcassets/AppIcon.appiconset/icon_256x256@1x.png" width="128" height="128" alt="Orb icon">
</p>

<h1 align="center">Orb</h1>

<p align="center">
  <strong>A quiet system monitor for your menu bar.</strong><br>
  The few numbers you actually look at, beautifully, and nothing else.
</p>

<p align="center">macOS 26+ · Apple Silicon · Swift &amp; SwiftUI · MIT</p>

---

Early days. See [PLAN.md](PLAN.md) for what Orb is, what it deliberately isn't, and the roadmap.

## Build

```sh
make run       # build and launch
make test      # unit tests
make install   # release build into /Applications
make perf      # CPU and memory of the running app
swift scripts/make-icon.swift   # redraw the app icon
```

Needs Xcode 26 and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

## Credits

The SMC temperature reader follows the approach of [Stats](https://github.com/exelban/stats) by Serhiy Mytrovtsiy (MIT).
