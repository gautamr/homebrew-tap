#!/usr/bin/env bash
# Usage: resolve-tag.sh [tag]
# Print the release tag to package. With an argument, validate it. Without one, ask GitHub for the
# latest final release of the upstream repository (a pre-release or a draft is never "latest").
#
# The tag is untrusted input: release names are chosen by whoever can publish upstream. It must be
# v<semver> (the form the upstream release workflow accepts) before any other script uses it. It is
# compared as data and never run, and the messages do not repeat it.
#
# Exit status: 0 with the tag on stdout; 2 when there is no final release yet (a normal state before
# the first one, so the scheduled run can end quietly); 1 for anything else.
#
# Environment: UPSTREAM_REPO (default gautamr/agent-layerz), GH_TOKEN for the lookup.
set -euo pipefail
upstream=${UPSTREAM_REPO:-gautamr/agent-layerz}
tag=${1:-}

if [ -z "$tag" ]; then
  if ! tag=$(gh api "repos/$upstream/releases/latest" --jq .tag_name 2>&1); then
    case $tag in
      *"HTTP 404"*)
        echo "resolve-tag: $upstream has no final release yet" >&2
        exit 2
        ;;
      *)
        echo "resolve-tag: could not read the latest release of $upstream" >&2
        exit 1
        ;;
    esac
  fi
fi

# grep matches line by line, so a tag with a line break could pass on one good line.
if [ "$(printf '%s' "$tag" | wc -l | tr -d ' ')" != 0 ]; then
  echo "resolve-tag: the tag contains a line break" >&2
  exit 1
fi

# Semantic Versioning 2.0.0 without build metadata, as in the upstream check-tag.sh.
num='(0|[1-9][0-9]*)'
ident='(0|[1-9][0-9]*|[0-9]*[A-Za-z-][0-9A-Za-z-]*)'
pattern="^v${num}\\.${num}\\.${num}(-${ident}(\\.${ident})*)?\$"
if ! printf '%s\n' "$tag" | LC_ALL=C grep -Eq "$pattern"; then
  echo "resolve-tag: the tag must be v<major>.<minor>.<patch> with an optional -<pre-release>" >&2
  exit 1
fi
printf '%s\n' "$tag"
