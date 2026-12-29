#!/bin/sh
# Installs Norm or updates it. "Check for Updates…" in Norm runs its own copy of this file, and shows the
# last line when it fails.
#   sh install.sh                     the newest release
#   sh install.sh Norm.zip            this file instead
#   sh install.sh --check Norm.zip    only checks that this file can be installed
set -eu

id=io.github.dmh.norm
newest=https://github.com/dmh/norm/releases/latest/download/Norm.zip
# The certificate that signs every release. With another one, "Check for Updates…" in the versions before
# refuses it.
signature="identifier \"$id\" and certificate leaf = H\"1d51c02bb7cb25e2f1871c694a21b07638c3477d\""

fail() {
	echo "$1" >&2
	exit 1
}

# A value from the Info.plist of an app; empty when there is none.
info() {
	plutil -extract "$2" raw "$1/Contents/Info.plist" 2>/dev/null || true
}

main() {
	only_check=
	if [ "${1:-}" = --check ]; then
		only_check=yes
		shift
	fi
	zip=${1:-}

	[ "$(sysctl -n hw.optional.arm64 2>/dev/null)" = 1 ] || fail "Norm needs a Mac with Apple silicon."

	work=$(mktemp -d)
	trap 'rm -rf "$work" 2>/dev/null || true' EXIT

	if [ -z "$zip" ]; then
		echo "Downloading Norm…"
		zip=$work/Norm.zip
		curl -fsSL --proto '=https' -o "$zip" "$newest" ||
			fail "Norm can't be downloaded. Check your internet connection and try again."
	fi
	ditto -x -k "$zip" "$work/new" || fail "This file can't be opened: $zip"
	new=$work/new/Norm.app
	codesign --verify --strict -R="$signature" "$new" 2>/dev/null ||
		fail "This Norm isn't signed by its author, so it isn't installed. Look for news at https://github.com/dmh/norm."
	[ -z "$only_check" ] || exit 0

	version=$(info "$new" CFBundleShortVersionString)
	needs=$(info "$new" LSMinimumSystemVersion)
	has=$(sw_vers -productVersion)
	[ "$(printf '%s\n' "$needs" "$has" | sort -V | head -n 1)" = "$needs" ] ||
		fail "Norm $version needs macOS $needs or later. This Mac has macOS $has."

	app=$HOME/Applications/Norm.app
	# Moved by hand: a second copy next to it would only confuse. $NORM_APP is the Norm that runs this script.
	# Left as is: the Norm of another user can't be replaced. This user gets a new one, and it quits the other one.
	for moved in /Applications/Norm.app "${NORM_APP:-}"; do
		if [ "$(info "$moved" CFBundleIdentifier)" = "$id" ] && [ -w "$moved" ] && [ -w "$(dirname "$moved")" ]; then
			app=$moved
		fi
	done
	options=
	if [ -e "$app" ]; then
		# Left as is: a Norm built before the first release (ID local.norm) stops here too. It was never released.
		[ "$(info "$app" CFBundleIdentifier)" = "$id" ] ||
			fail "Another app has this place: $app. Quit it, move it away and try again."
		mv "$app" "$work/old.app" ||
			fail "macOS doesn't let this app replace Norm. Allow it in System Settings, under Privacy & Security, App Management."
	else
		mkdir -p "$(dirname "$app")"
		options=--start-at-login
	fi
	if ! mv "$new" "$app"; then
		[ ! -e "$work/old.app" ] || mv "$work/old.app" "$app"
		fail "Norm can't be put in this place: $app"
	fi

	# The old Norm saves the usual levels when it quits, so the new one must not start before that.
	# -a: when Norm runs this script, it is an ancestor, and pkill leaves those out.
	# sed: pkill takes a pattern, and a folder can have a name like "Tools (old)".
	old="^$(printf '%s' "$app" | sed 's/[][\.*^$()+?{}|]/\\&/g')/Contents/MacOS/Norm"
	pkill -a -f "$old" || true
	for _ in 1 2 3 4 5 6 7 8 9 10; do
		pgrep -a -f "$old" >/dev/null || break
		sleep 0.3
	done
	# -n: for a moment macOS still takes the old Norm for running, and then a plain `open` often fails.
	open -n "$app" --args $options || fail "Norm $version is installed, but it didn't start. Open it: $app"
	echo "Norm $version is installed and running: its three icons are in the menu bar."
}

# The last line, so that half a download does nothing.
main "$@"
