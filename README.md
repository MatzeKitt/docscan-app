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

## Crash reports

When DocScan crashes, it sends a report to the developer the next time it starts, so the crash can be fixed. To turn that off, tap the gear and turn off "Send crash reports".

The reports go to `rustrak.kittmedia.com`, the developer's own server. It runs [Rustrak](https://rustrak.dev), an open source error tracker, so no third party receives them. The app creates them with the [Sentry SDK](https://github.com/getsentry/sentry-cocoa).

A report contains:

- where in the code the app crashed, and what its other threads were doing at that moment
- the error message, and the file paths of the app and the system libraries it uses
- the version of the app and when it was started
- the device model, the system version, the region setting and the memory

It contains no name, no account and no ID of you or your device. As with every connection, the server sees the IP address the report comes from. Nothing is sent unless the app crashes: no usage statistics, no network requests and no screenshots.

For development: [`CrashReporter.swift`](Sources/CrashReporter.swift) is the same in all of the developer's apps, and [`CrashReporterDSN.swift`](Sources/CrashReporterDSN.swift) names the Rustrak project the reports go to, one per app and platform. Debug builds report nothing, unless they get a DSN in the environment variable `CRASH_REPORTER_DSN`. Then `kill -SEGV <pid>` makes a report to try it with. Crashes aren't reported while a debugger is attached.

## Releasing

Pushing a version tag builds the app in Xcode Cloud and uploads it to TestFlight:

```sh
git tag -a v1.2.3 -m "Release notes in Markdown"
git push origin v1.2.3
```

Tags must look like `v1.2.3`. The generated Xcode project isn't committed, so
[ci_scripts/ci_post_clone.sh](ci_scripts/ci_post_clone.sh) prepares each build right after Xcode
Cloud clones the repo. It sets `MARKETING_VERSION` from the tag and `CURRENT_PROJECT_VERSION` from
Xcode Cloud's build number, installs XcodeGen, generates the project, resolves its packages and
writes a `Config/Signing.local.xcconfig` with Automatic signing for iOS. Xcode Cloud manages the
certificates and profiles. The tag message becomes the "What to Test" notes in TestFlight, at most
4000 characters. Afterwards, raise `MARKETING_VERSION` in [project.yml](project.yml) to the
released version, so local builds match.

The workflow itself lives in App Store Connect. To set it up again, open the generated project in
Xcode, choose Integrate → Create Workflow, and configure:

- **Start condition:** tag changes, for tags beginning with `v`
- **Action:** archive the `DocScan` scheme for iOS, with App Store Connect as the distribution
  preparation
- **Post-action:** TestFlight internal testing

The app's privacy manifest is [PrivacyInfo.xcprivacy](Resources/PrivacyInfo.xcprivacy). It
declares `UserDefaults` for the crash report setting; the crash reports themselves are declared in
the Sentry SDK's own manifest. Update it when the code starts using another required-reason API.

The primary (light) app icon must not have an alpha channel, or App Store Connect rejects the
upload. [Tools/generate_icon.swift](Tools/generate_icon.swift) renders it without one.

To archive and upload by hand instead, use Product → Archive with "Any iOS Device" and then
Distribute App → TestFlight & App Store. Each upload of the same version needs a higher
`CURRENT_PROJECT_VERSION`.

## Configuration notes

- **Bundle ID** is `com.kittmedia.docscan`. It must match the App ID and the App Store Connect
  record.
