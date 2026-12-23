#!/usr/bin/env bash
# Builds and publishes a Rayfield Gen2 bundle from this machine.
#
#   scripts/publish.sh release [--dry-run] [--force] [--commit <rev>]
#   scripts/publish.sh preview [--dry-run] [--commit <rev>]
#
# release  tags version.txt on a commit of origin/main and marks it latest
# preview  replaces the rolling `preview` prerelease with the tip of origin/dev
# --dry-run  everything except publishing; the files are left in build/publish/
# --force    rebuild a version already released, only from the commit its tag is on
#
# The commit is built in a fresh checkout, so nothing lying in this one gets in.
set -euo pipefail

die() {
    echo "publish: $*" >&2
    exit 1
}

MODE="${1:-}"
[ "$MODE" = release ] || [ "$MODE" = preview ] || die "usage: scripts/publish.sh release|preview [--dry-run] [--force] [--commit <rev>]"
shift

DRY_RUN=false
FORCE=false
REV=HEAD
while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run) DRY_RUN=true ;;
        --force) FORCE=true ;;
        --commit)
            [ $# -gt 1 ] || die "--commit needs a revision"
            REV="$2"
            shift
            ;;
        *) die "unknown argument $1" ;;
    esac
    shift
done

export PATH="$HOME/.rokit/bin:$PATH"
for tool in git gh make node rokit sha256sum flock; do
    command -v "$tool" >/dev/null || die "$tool is not installed"
done

ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"

exec 9>"$(git rev-parse --git-common-dir)/publish.lock"
flock -n 9 || die "another publish is running"

STATUS="$(git status --porcelain)" || die "cannot read the working tree"
[ -z "$STATUS" ] || die "the working tree is dirty; commit or stash first"

git fetch --quiet origin main dev || die "cannot fetch origin"
COMMIT="$(git rev-parse --verify --quiet "$REV^{commit}")" || die "no such commit: $REV"

if [ "$MODE" = release ]; then
    git merge-base --is-ancestor "$COMMIT" origin/main || die "$COMMIT is not on origin/main"
else
    # the preview tag rolls, so anything but the tip would move it backwards
    [ "$COMMIT" = "$(git rev-parse origin/dev)" ] || die "$COMMIT is not the tip of origin/dev"
fi

GH_REPO="$(gh repo view "$(git remote get-url origin)" --json nameWithOwner --jq .nameWithOwner)" \
    || die "cannot read the repository from GitHub"
export GH_REPO

SHORT="$(git rev-parse --short "$COMMIT")"
VERSION="$(git show "$COMMIT:version.txt" | tr -d '[:space:]')"
[ -n "$VERSION" ] || die "version.txt is empty"

# Prints "yes" or "no". Anything but a clear answer from GitHub stops the run.
release_exists() {
    local out
    if out="$(gh api "repos/$GH_REPO/releases/tags/$1" 2>&1)"; then
        echo yes
    elif grep -q 'HTTP 404' <<<"$out"; then
        echo no
    else
        die "cannot tell whether release $1 exists: $out"
    fi
}

EXISTS=no
if [ "$MODE" = release ]; then
    # a tag can exist without a release, and `gh release create` would reuse it wherever it points
    REFS="$(git ls-remote origin "refs/tags/$VERSION" "refs/tags/$VERSION^{}")" || die "cannot read the tags on origin"
    TAG_COMMIT="$(tail -n1 <<<"$REFS" | cut -f1)"
    EXISTS="$(release_exists "$VERSION")"
    if [ "$EXISTS" = yes ] && [ "$FORCE" = false ]; then
        echo "Release $VERSION already exists. Bump version.txt (or pass --force) to cut a new one."
        exit 0
    fi
    if [ -n "$TAG_COMMIT" ] && [ "$TAG_COMMIT" != "$COMMIT" ]; then
        die "tag $VERSION points at $TAG_COMMIT but this build is $COMMIT; refusing to move it or replace its assets"
    fi
fi

WORK="$(mktemp -d)"
cleanup() {
    cd "$ROOT"
    git -C "$ROOT" worktree remove --force "$WORK/src" >/dev/null 2>&1 || true
    rm -rf "$WORK"
}
trap cleanup EXIT
git worktree add --quiet --detach "$WORK/src" "$COMMIT"
cd "$WORK/src"

make install
# never ship a red commit
make ci
node --test "worker/test/*.test.ts"
make bundle

# a header so the served file says what it is at a glance. loadstring ignores comments.
{
    if [ "$MODE" = release ]; then
        printf -- '-- Rayfield Gen2 v%s (%s)\n' "$VERSION" "$SHORT"
        printf -- '-- loadstring(game:HttpGet("https://sirius.menu/gen2"))()\n'
    else
        printf -- '-- Rayfield Gen2 v%s-preview (%s, %s)\n' "$VERSION" "$SHORT" "$(date -u +%Y-%m-%d)"
        printf -- '-- loadstring(game:HttpGet("https://sirius.menu/gen2-preview"))()\n'
    fi
    printf -- '--\n'
    printf -- '-- Copyright (c) 2026 Corridon Capital\n'
    printf -- '-- This Source Code Form is subject to the terms of the Mozilla Public\n'
    printf -- '-- License, v. 2.0. If a copy of the MPL was not distributed with this\n'
    printf -- '-- file, You can obtain one at https://mozilla.org/MPL/2.0/.\n'
    printf -- '--\n--\n'
    cat build/bundled.luau
} >build/bundled.luau.stamped
mv build/bundled.luau.stamped build/bundled.luau

# bundled.txt is what the loadstring URL serves, so it gets a checksum too.
# bare filenames, so `sha256sum -c` works from a folder of downloaded assets
cp build/bundled.luau build/bundled.txt
(cd build && sha256sum bundled.luau bundled.txt >checksums.sha256 && sha256sum --check --quiet checksums.sha256)

OUT="$ROOT/build/publish"
mkdir -p "$OUT"
cp build/bundled.luau build/bundled.txt build/checksums.sha256 "$OUT/"
ASSETS=("$OUT/bundled.luau" "$OUT/bundled.txt" "$OUT/checksums.sha256")

if [ "$MODE" = release ]; then
    TITLE="Rayfield Gen2 $VERSION"
    {
        printf 'The `%s` release of Rayfield Gen2.\n\n' "$VERSION"
        printf '    local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))()\n\n'
        printf 'Docs: https://docs.sirius.menu/rayfield-gen2\n'
    } >"$OUT/notes.md"
else
    TITLE="Rayfield Gen2 preview ($SHORT)"
    {
        printf 'Rolling preview build of Rayfield Gen2, cut from `dev`.\n\n'
        printf '    local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2-preview"))()\n\n'
        printf 'Built from `%s`, on the way to v%s. This tag moves with every green commit on dev and is not a supported release - use the stable loadstring for anything you ship.\n\n' "$SHORT" "$VERSION"
        printf 'Docs: https://docs.sirius.menu/rayfield-gen2\n'
    } >"$OUT/notes.md"
fi

if [ "$DRY_RUN" = true ]; then
    echo "Dry run: would publish \"$TITLE\" on $COMMIT to $GH_REPO. Files are in $OUT"
elif [ "$MODE" = release ]; then
    if [ "$EXISTS" = yes ]; then
        gh release upload "$VERSION" --clobber "${ASSETS[@]}"
    else
        # tag the exact commit that was built, not wherever main is by now
        gh release create "$VERSION" --target "$COMMIT" --latest \
            --title "$TITLE" --notes-file "$OUT/notes.md" "${ASSETS[@]}"
    fi
else
    # Recreated rather than edited: `gh release edit` moves the release but leaves the git
    # tag on the old commit. The Worker serves its last copy through the gap.
    HAS_PREVIEW="$(release_exists preview)"
    if [ "$HAS_PREVIEW" = yes ]; then
        gh release delete preview --yes --cleanup-tag
    fi
    gh release create preview --prerelease --target "$COMMIT" \
        --title "$TITLE" --notes-file "$OUT/notes.md" "${ASSETS[@]}"
fi

DIGEST="$(sha256sum "$OUT/bundled.luau" | cut -d' ' -f1)"
echo "bundled.luau SHA-256: $DIGEST"
if [ "$MODE" = release ]; then
    printf '\nTo ship %s to sirius.menu/gen2, set these in worker/wrangler.jsonc, then run `npx wrangler deploy` from worker/:\n\n' "$VERSION"
    printf '"GEN2_TAG": "%s",\n"GEN2_SHA256_ALLOWLIST": "%s"\n' "$VERSION" "$DIGEST"
fi
