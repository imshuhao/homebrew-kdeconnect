#!/bin/bash
# Set `depends_on macos:` in the cask's on_<arch> block to the minimum macOS
# that arch's DMG declares, so an upstream bump can't fail `brew audit`.
#
# Usage: sync-min-macos.sh <cask file> <arm|intel> <dmg>
set -euo pipefail

cask="$1" arch="$2" dmg="$3"
block="/^  on_${arch} do/,/^  end/"

mount_point="$(mktemp -d)"
trap 'hdiutil detach "$mount_point" >/dev/null 2>&1 || true; rmdir "$mount_point" || true' EXIT
# PAGER and "Y" get past a license prompt, should the DMG ever carry one.
PAGER="cat" hdiutil attach -nobrowse -readonly -mountpoint "$mount_point" "$dmg" >/dev/null <<< "Y"

# Like `brew audit`: prefer Info.plist, else the main binary's deployment target
# (KDE's builds only declare the latter).
contents="$mount_point/KDE Connect.app/Contents"
if ! min_version="$(plutil -extract LSMinimumSystemVersion raw "$contents/Info.plist" 2>/dev/null)"; then
  binary="$contents/MacOS/$(plutil -extract CFBundleExecutable raw "$contents/Info.plist")"
  min_version="$(vtool -show-build "$binary" | awk '!v && ($1 == "minos" || $1 == "version") { v = $2 } END { print v }')"
fi
if [ -z "$min_version" ]; then
  echo "The $arch DMG declares no minimum macOS." >&2
  exit 1
fi
min_macos="$(brew ruby -e 'puts MacOSVersion.new(ARGV.last).strip_patch.to_sym' -- "$min_version")"
if [ -z "$min_macos" ] || [ "$min_macos" = "dunno" ]; then
  echo "Homebrew doesn't know macOS $min_version (required by the $arch DMG)." >&2
  exit 1
fi

/usr/bin/sed -i '' "${block}s/depends_on macos: :[a-z_]*/depends_on macos: :${min_macos}/" "$cask"
if ! grep -q "depends_on macos: :${min_macos}\$" <<< "$(/usr/bin/sed -n "${block}p" "$cask")"; then
  echo "No \`depends_on macos:\` to update in the on_${arch} block of $cask." >&2
  exit 1
fi
echo "$arch: minimum macOS $min_version (:$min_macos)"
