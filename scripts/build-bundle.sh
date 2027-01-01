#!/usr/bin/env bash
# Checks this checkout and builds its bundle, with the version stamped on top.
#
#   scripts/build-bundle.sh release|preview <output folder>
#
# Cloudflare Pages runs it on every push to main and dev (project gen2-builds, build
# command `scripts/build-bundle.sh auto dist`; `auto` is release on main, preview on
# any other branch). It needs no credentials and publishes nothing itself.
set -euo pipefail

die() {
    echo "build-bundle: $*" >&2
    exit 1
}

CHANNEL="${1:-}"
OUT="${2:-}"
[ "$CHANNEL" != auto ] || { [ "${CF_PAGES_BRANCH:-}" = main ] && CHANNEL=release || CHANNEL=preview; }
[ "$CHANNEL" = release ] || [ "$CHANNEL" = preview ] || die "usage: scripts/build-bundle.sh release|preview|auto <output folder>"
[ -n "$OUT" ] || die "no output folder"

cd "$(dirname "$0")/.."
export PATH="$HOME/.rokit/bin:$PATH"

if ! command -v rokit >/dev/null; then
    [ "$(uname -sm)" = "Linux x86_64" ] || die "install Rokit first: https://github.com/rojo-rbx/rokit"
    TMP="$(mktemp -d)"
    curl -fsSL -o "$TMP/rokit.zip" https://github.com/rojo-rbx/rokit/releases/download/v1.2.0/rokit-1.2.0-linux-x86_64.zip
    echo "951a7f3ec3d2a5e021fd1867d32f69f010ee4c2927f644b759578afc59c65fc0  $TMP/rokit.zip" | sha256sum --check --quiet
    unzip -q "$TMP/rokit.zip" -d "$TMP"
    mkdir -p "$HOME/.rokit/bin"
    install -m755 "$TMP/rokit" "$HOME/.rokit/bin/rokit"
    rm -rf "$TMP"
fi

make install
# never ship a red commit
make ci
node --test "worker/test/*.test.ts"
make bundle

COMMIT="$(git rev-parse HEAD)"
SHORT="${COMMIT:0:8}"
# the commit's year, so rebuilding a commit gives the same file
YEAR="$(git show -s --format=%cd --date=format:%Y HEAD)"
VERSION="$(tr -d '[:space:]' <version.txt)"
[ -n "$VERSION" ] || die "version.txt is empty"

mkdir -p "$OUT"
# a header so the served file says what it is at a glance. loadstring ignores comments.
{
    if [ "$CHANNEL" = release ]; then
        printf -- '-- Rayfield Gen2 v%s (%s)\n' "$VERSION" "$SHORT"
        printf -- '-- loadstring(game:HttpGet("https://sirius.menu/gen2"))()\n'
    else
        printf -- '-- Rayfield Gen2 v%s-preview (%s, %s)\n' "$VERSION" "$SHORT" "$(date -u +%Y-%m-%d)"
        printf -- '-- loadstring(game:HttpGet("https://sirius.menu/gen2-preview"))()\n'
    fi
    printf -- '--\n'
    printf -- '-- Copyright (c) 2026-%s Sirius International Limited\n' "$YEAR"
    printf -- '-- This Source Code Form is subject to the terms of the Mozilla Public\n'
    printf -- '-- License, v. 2.0. If a copy of the MPL was not distributed with this\n'
    printf -- '-- file, You can obtain one at https://mozilla.org/MPL/2.0/.\n'
    printf -- '--\n--\n'
    cat build/bundled.luau
} >"$OUT/bundled.luau"

# bundled.txt is the same file for people downloading it by hand.
# bare filenames, so `sha256sum -c` works from a folder of downloaded assets
cp "$OUT/bundled.luau" "$OUT/bundled.txt"
(cd "$OUT" && sha256sum bundled.luau bundled.txt >checksums.sha256)
printf '{"channel":"%s","version":"%s","commit":"%s","sha256":"%s"}\n' \
    "$CHANNEL" "$VERSION" "$COMMIT" "$(cut -d' ' -f1 "$OUT/checksums.sha256" | head -n1)" >"$OUT/build.json"
cat "$OUT/build.json"
