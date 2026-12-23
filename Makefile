export DEVELOPER_DIR ?= /Applications/Xcode.app/Contents/Developer

# Ad-hoc signing by default. An ad-hoc signature changes on every build, so anything macOS ties
# to the signature (launch at login, notification permission) resets each time. Set SIGN_IDENTITY
# to a stable certificate in Local.mk (gitignored) to avoid that:
#   SIGN_IDENTITY = My Self-Signed Cert
SIGN_IDENTITY ?= -
-include Local.mk

XCB = xcodebuild -scheme Vial -destination 'platform=macOS' -derivedDataPath build.noindex \
	CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$(SIGN_IDENTITY)"
APP = build.noindex/Build/Products/Debug/Vial.app

# Run xcodebuild, show only the lines matching $(2), and exit with xcodebuild's own status so a
# failed build stops make (a plain pipe into grep would hide the failure).
define run_xcb
log=$$(mktemp); $(XCB) $(1) >$$log 2>&1; status=$$?; \
grep -E "$(2)" $$log | grep -v -e SourcePackages -e iOSSimulator; rm -f $$log; exit $$status
endef

.PHONY: generate build test lint run install perf clean release

generate:
	@xcodegen generate -q

build: generate
	@$(call run_xcb,build,error:|warning:|\*\* BUILD)

test: generate
	@$(call run_xcb,test,error:|✔|✘|\*\* TEST)

# Style and correctness checks. Needs SwiftLint: brew install swiftlint
lint:
	@swiftlint lint --quiet --strict

run: build
	@pkill -x Vial || true
	@open $(APP)

# Release build copied to /Applications, replacing (and relaunching) any running copy.
install: generate
	@$(call run_xcb,-configuration Release build,error:|\*\* BUILD)
	@osascript -e 'quit app "Vial"' 2>/dev/null || true
	@while pgrep -xq Vial; do sleep 0.2; done
	@# Vial was called Orb before 0.3.0. Don't leave the old app behind.
	@osascript -e 'quit app "Orb"' 2>/dev/null || true
	@rm -rf /Applications/Orb.app /Applications/Vial.app
	@ditto build.noindex/Build/Products/Release/Vial.app /Applications/Vial.app
	@echo "Installed to /Applications/Vial.app"
	@open /Applications/Vial.app

# CPU and memory of the running app against its budget (0.3% CPU, 40 MB). Use after make install.
perf:
	@scripts/perf.sh

# Publish a GitHub release and update the Homebrew cask. DRY_RUN=1 only builds the zip.
release: generate
	@SIGN_IDENTITY="$(SIGN_IDENTITY)" scripts/release.sh Vial "arm64"

clean:
	rm -rf build.noindex Vial.xcodeproj
