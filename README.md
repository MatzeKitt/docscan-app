# DocScan

An iOS 26 SwiftUI app that scans documents into PDFs, reads their text and names them from the
extracted metadata.

## Development

### Requirements

- Xcode 26 with the iOS 26 Simulator runtime
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`

### Generate & run

**There is no `.xcodeproj` in the repository.** [project.yml](project.yml) is the source of truth
and the generated project is gitignored. Generate it first:

```bash
make generate      # xcodegen generate
open DocScan.xcodeproj
```

Re-run it whenever `project.yml` changes or a file is added. Pick an iOS 26 simulator and Run.
From the command line:

```bash
make build         # build for the iOS Simulator (iPhone 17 Pro)
make icon          # render the app icon variants from Tools/generate_icon.swift
make clean         # remove build products and the generated project
```

Scanning with the camera and the on-device Apple Intelligence extraction only work on a device.
In the Simulator, DEBUG builds take the launch argument `-seedSample N`, which runs the whole
pipeline N times on a bundled sample invoice, and `-selectAll`.

### Signing

The Simulator build is **ad-hoc signed** and needs no Apple account. The settings live in
[Config/Signing.xcconfig](Config/Signing.xcconfig), not in `project.yml`.

To run on a device or archive for TestFlight, copy
[Config/Signing.local.xcconfig.example](Config/Signing.local.xcconfig.example) to
`Config/Signing.local.xcconfig` (gitignored), fill in your team and regenerate. iOS devices then
sign Automatically with that team. Don't set signing in Xcode's Signing pane instead: it writes
target-level settings, which outrank the file and are lost on `make generate`.

## Releasing

The app goes to TestFlight through Xcode Cloud. The generated Xcode project isn't committed, so
[ci_scripts/ci_post_clone.sh](ci_scripts/ci_post_clone.sh) runs right after Xcode Cloud clones the
repo. It installs XcodeGen, generates the project and writes a `Config/Signing.local.xcconfig` with
Automatic signing for iOS. Xcode Cloud manages the certificates and profiles, and sets the build
number itself. For a new version, raise `MARKETING_VERSION` in [project.yml](project.yml).

The app's privacy manifest is [PrivacyInfo.xcprivacy](Resources/PrivacyInfo.xcprivacy). It
declares no required-reason API, since the app's own code uses none. Update it when that changes,
for example when a setting moves into `UserDefaults` or `@AppStorage`.

The primary (light) app icon must not have an alpha channel, or App Store Connect rejects the
upload. [Tools/generate_icon.swift](Tools/generate_icon.swift) renders it without one.

To archive and upload by hand instead, use Product → Archive with "Any iOS Device" and then
Distribute App → TestFlight & App Store. Each upload of the same version needs a higher
`CURRENT_PROJECT_VERSION`.

## Configuration notes

- **Bundle ID** is `com.kittmedia.docscan`. It must match the App ID and the App Store Connect
  record.
