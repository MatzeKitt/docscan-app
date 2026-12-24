#!/bin/zsh
#
# Xcode Cloud runs this right after cloning, before it builds anything.
#
# The Xcode project isn't committed, since `project.yml` is the source of truth. So this script
# sets the version, generates the project, resolves its packages and sets up iOS signing. Nothing it
# produces is committed, so nothing can drift from the spec.
#
# A tag like v1.2.3 becomes the version (CFBundleShortVersionString). The build number
# (CFBundleVersion) is Xcode Cloud's, as App Store Connect needs a new one for every upload. The
# tag message becomes the notes for TestFlight testers.

set -euo pipefail

if [[ "${CI:-}" != "TRUE" ]]; then
	echo "This script runs on Xcode Cloud only, as it changes project.yml." >&2
	exit 1
fi

cd "$CI_PRIMARY_REPOSITORY_PATH"

if [[ -n "${CI_TAG:-}" ]]; then
	version="${CI_TAG#v}"
	pattern='^[0-9]+\.[0-9]+\.[0-9]+$'
	if [[ ! "$version" =~ $pattern ]]; then
		echo "error: Tag $CI_TAG isn't a version like v1.2.3." >&2
		exit 1
	fi
	sed -i '' -E "s/^( +MARKETING_VERSION: ).*/\1\"$version\"/" project.yml

	# Annotated tags carry the release notes; a clone may not have the tag object yet. The braces
	# matter: zsh reads `$CI_TAG:r` as its `:r` modifier, which strips the ".0" of "v1.0.0".
	git fetch --quiet --force origin "refs/tags/${CI_TAG}:refs/tags/${CI_TAG}" || true
	notes="$(git for-each-ref "refs/tags/$CI_TAG" --format='%(contents)')"
	if [[ -n "$notes" ]]; then
		mkdir -p TestFlight
		# TestFlight takes at most 4000 characters.
		print -r -- "${notes[1,4000]}" > TestFlight/WhatToTest.en-US.txt
	fi
fi

sed -i '' -E "s/^( +CURRENT_PROJECT_VERSION: ).*/\1\"$CI_BUILD_NUMBER\"/" project.yml
grep -E "^ +(MARKETING_VERSION|CURRENT_PROJECT_VERSION):" project.yml

# No `brew update` first: it takes minutes on a fresh runner and only matters if a newer XcodeGen
# than the preinstalled formula is needed.
export HOMEBREW_NO_AUTO_UPDATE=1
export HOMEBREW_NO_INSTALL_CLEANUP=1
brew install xcodegen

xcodegen generate

# Xcode Cloud builds with automatic package resolution turned off, so a `Package.resolved` has to
# exist already. A committed copy would drift from `project.yml`, so this produces it from the spec
# on every build. Xcode Cloud turns resolution off through Xcode's user defaults, for this command
# too, hence the overrides.
xcodebuild -resolvePackageDependencies -project DocScan.xcodeproj -scheme DocScan \
	-IDEDisableAutomaticPackageResolution=NO \
	-IDEPackageOnlyUseVersionsFromResolvedFile=NO

# The committed `Signing.xcconfig` signs ad-hoc, which can't produce an iOS archive. Its
# `#include?` picks this file up, as it does a developer's own local copy. Xcode Cloud manages the
# certificates and profiles itself; it only needs Automatic style and the team. Same values as
# `Signing.local.xcconfig.example`.
cat > Config/Signing.local.xcconfig <<'XCCONFIG'
// Written by ci_scripts/ci_post_clone.sh for Xcode Cloud.
CODE_SIGN_STYLE[sdk=iphoneos*] = Automatic
CODE_SIGN_IDENTITY[sdk=iphoneos*] = Apple Development
DEVELOPMENT_TEAM[sdk=iphoneos*] = QR2CW5GWB2
XCCONFIG
