#!/usr/bin/env bash
# Publishes a Rayfield Gen2 release. Runs on any computer with git, curl and a signed-in gh.
#
#   scripts/publish.sh [--dry-run] [--local] [--force] [--commit <rev>]
#
# Tags version.txt on a commit of origin/main and marks the release latest. The bundle is
# the one Cloudflare checked and built for that commit (scripts/build-bundle.sh).
# --dry-run  everything except publishing; the files are left in build/publish/
# --local    build it here instead, in a fresh checkout; needs the whole toolchain
# --force    replace the files of a version already released, only from the commit its tag is on
#
# Previews need no command: every push to dev is built and served by itself.
set -euo pipefail

die() {
    echo "publish: $*" >&2
    exit 1
}

BUILDS="${GEN2_BUILDS_URL:-https://gen2-builds.pages.dev}"
DRY_RUN=false
LOCAL=false
FORCE=false
REV=HEAD
while [ $# -gt 0 ]; do
    case "$1" in
        --dry-run) DRY_RUN=true ;;
        --force) FORCE=true ;;
        --local) LOCAL=true ;;
        --commit)
            [ $# -gt 1 ] || die "--commit needs a revision"
            REV="$2"
            shift
            ;;
        *) die "unknown argument $1" ;;
    esac
    shift
done

for tool in git gh curl; do
    command -v "$tool" >/dev/null || die "$tool is not installed"
done

ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"

STATUS="$(git status --porcelain)" || die "cannot read the working tree"
[ -z "$STATUS" ] || die "the working tree is dirty; commit or stash first"

git fetch --quiet origin main || die "cannot fetch origin"
COMMIT="$(git rev-parse --verify --quiet "$REV^{commit}")" || die "no such commit: $REV"

git merge-base --is-ancestor "$COMMIT" origin/main || die "$COMMIT is not on origin/main"

GH_REPO="$(gh repo view "$(git remote get-url origin)" --json nameWithOwner --jq .nameWithOwner)" \
    || die "cannot read the repository from GitHub"
export GH_REPO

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

sha256() { if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1; }

OUT="$ROOT/build/publish"
rm -rf "$OUT"
mkdir -p "$OUT"
if [ "$LOCAL" = true ]; then
    WORK="$(mktemp -d)"
    trap 'cd "$ROOT"; git worktree remove --force "$WORK/src" >/dev/null 2>&1 || true; rm -rf "$WORK"' EXIT
    git worktree add --quiet --detach "$WORK/src" "$COMMIT"
    "$WORK/src/scripts/build-bundle.sh" release "$OUT"
else
    for file in build.json bundled.luau bundled.txt checksums.sha256; do
        # each build has its own query, so an older copy can't come from a cache
        curl -fsSL -o "$OUT/$file" "$BUILDS/$file?$COMMIT" || die "cannot fetch $file from $BUILDS"
    done
fi
grep -q "\"channel\":\"release\".*\"version\":\"$VERSION\".*\"commit\":\"$COMMIT\"" "$OUT/build.json" \
    || die "the build there is $(cat "$OUT/build.json"), not $VERSION on $COMMIT. It may still be building, or its checks failed."
DIGEST="$(sha256 "$OUT/bundled.luau")"
grep -q "$DIGEST" "$OUT/build.json" || die "bundled.luau doesn't match the digest in build.json"
[ "$(sha256 "$OUT/bundled.txt")" = "$DIGEST" ] || die "bundled.txt differs from bundled.luau"
ASSETS=("$OUT/bundled.luau" "$OUT/bundled.txt" "$OUT/checksums.sha256")

TITLE="Rayfield Gen2 $VERSION"
{
    printf 'The `%s` release of Rayfield Gen2.\n\n' "$VERSION"
    printf '    local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))()\n\n'
    printf 'Docs: https://docs.sirius.menu/rayfield-gen2\n'
} >"$OUT/notes.md"

if [ "$DRY_RUN" = true ]; then
    echo "Dry run: would publish \"$TITLE\" on $COMMIT to $GH_REPO. Files are in $OUT"
elif [ "$EXISTS" = yes ]; then
    gh release upload "$VERSION" --clobber "${ASSETS[@]}"
else
    # tag the exact commit that was built, not wherever main is by now
    gh release create "$VERSION" --target "$COMMIT" --latest \
        --title "$TITLE" --notes-file "$OUT/notes.md" "${ASSETS[@]}"
fi

echo "bundled.luau SHA-256: $DIGEST"
printf '\nTo ship %s to sirius.menu/gen2, set these in worker/wrangler.jsonc, then run `npx wrangler deploy` from worker/:\n\n' "$VERSION"
printf '"GEN2_TAG": "%s",\n"GEN2_SHA256_ALLOWLIST": "%s"\n' "$VERSION" "$DIGEST"
