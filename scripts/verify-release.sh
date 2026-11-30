#!/usr/bin/env bash
# Usage: verify-release.sh <tag> <download-dir> <verified-file>
# Check the four release archives downloaded into <download-dir> (with SHA256SUMS) and, only if
# every check passes for every archive, write <verified-file>: one `<sha-256>  <archive name>` line
# per archive. render-formula.sh reads that file and nothing else, so a formula can only name an
# archive that passed here. On any failure the script exits non-zero and writes nothing.
#
# For each archive:
#   1. the SHA-256 of the file equals the line for it in SHA256SUMS;
#   2. `gh attestation verify` accepts it for the upstream repository, its release workflow file
#      as the signer, the tag as the source ref, and a GitHub-hosted runner;
#   3. the archive lists the `alz` binary in the one folder named like the archive.
# Nothing is unpacked here: the archive is data, and the checks read its hash, its attestation and
# its file list only.
#
# Environment: UPSTREAM_REPO (default gautamr/agent-layerz), GH_TOKEN for the attestation lookup.
set -euo pipefail
here=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
tag=$("$here/resolve-tag.sh" "${1:?usage: verify-release.sh <tag> <download-dir> <verified-file>}")
dir=${2:?missing download directory}
verified=${3:?missing output file}
upstream=${UPSTREAM_REPO:-gautamr/agent-layerz}
version=${tag#v}
targets="aarch64-apple-darwin x86_64-apple-darwin aarch64-unknown-linux-musl x86_64-unknown-linux-musl"

fail() {
  echo "verify-release: $*" >&2
  exit 1
}

sha256() {
  if command -v sha256sum > /dev/null 2>&1; then
    sha256sum "$1" | cut -d ' ' -f 1
  else
    shasum -a 256 "$1" | cut -d ' ' -f 1
  fi
}

# The folder must hold exactly the four archives and SHA256SUMS, so nothing unchecked sits beside
# them.
expected=$(
  {
    echo SHA256SUMS
    for target in $targets; do echo "alz-$version-$target.tar.gz"; done
  } | LC_ALL=C sort
)
found=$(find "$dir" -mindepth 1 -maxdepth 1 -exec basename {} \; | LC_ALL=C sort)
[ "$found" = "$expected" ] || fail "the download folder does not hold exactly SHA256SUMS and the four archives of $tag"

sums="$dir/SHA256SUMS"
[ "$(wc -l < "$sums" | tr -d ' ')" = 4 ] || fail "SHA256SUMS must have exactly four lines"

lines=""
for target in $targets; do
  name="alz-$version-$target.tar.gz"
  archive="$dir/$name"

  # (1) The sum: exactly one line for this archive, in the sha256sum format, equal to the file's.
  matching=$(grep -c -F -x -e "$(printf '%s  %s' "$(sha256 "$archive")" "$name")" "$sums" || true)
  [ "$matching" = 1 ] || fail "the SHA-256 of $name is not the one in SHA256SUMS"
  sum=$(sha256 "$archive")
  printf '%s' "$sum" | LC_ALL=C grep -Eq '^[0-9a-f]{64}$' || fail "the SHA-256 of $name is malformed"

  # (2) The attestation. The signer is the release workflow file of the upstream repository, the
  # source ref is the release tag, and a self-hosted runner is refused.
  gh attestation verify "$archive" \
    --repo "$upstream" \
    --signer-workflow "$upstream/.github/workflows/release.yml" \
    --source-ref "refs/tags/$tag" \
    --deny-self-hosted-runners \
    || fail "the attestation of $name does not verify"

  # (3) The layout. The list is kept in a variable first, so that `grep -q` stopping early cannot
  # fail the pipe.
  entries=$(tar -tzf "$archive")
  folder="alz-$version-$target"
  printf '%s\n' "$entries" | grep -Fxq -e "$folder/alz" || fail "$name has no $folder/alz"
  outside=$(printf '%s\n' "$entries" | awk -v prefix="$folder/" 'index($0, prefix) != 1')
  [ -z "$outside" ] || fail "$name holds entries outside $folder"

  lines="$lines$sum  $name
"
done

# Written only now, and in one step, so a failure above leaves no file for the next step to use.
tmp=$(mktemp "$verified.XXXXXX")
printf '%s' "$lines" > "$tmp"
mv "$tmp" "$verified"
echo "verify-release: all four archives of $tag verified"
