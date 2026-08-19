#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Sync the Trusty source tree.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../build/env.sh"

TRUSTY_TREE=${TRUSTY_TREE:-$PROJECT_ROOT/trusty/tree}
[[ $TRUSTY_TREE == /* ]] || TRUSTY_TREE=$PWD/$TRUSTY_TREE
TRUSTY_MANIFEST_URL=https://android.googlesource.com/trusty/manifest
USE_PINNED_MANIFEST=1
[[ ${1:-} == --tip ]] && USE_PINNED_MANIFEST=0

command -v repo >/dev/null || die "the repo launcher is not on PATH"
python3 -c 'import sys; sys.exit(sys.version_info < (3, 11))' ||
	die "python3 is $(python3 -V), Trusty's build.py needs 3.11 or newer"

mkdir -p "$TRUSTY_TREE"
cd "$TRUSTY_TREE"

repo init -u "$TRUSTY_MANIFEST_URL" -b main --depth=1 --no-use-superproject

if ((USE_PINNED_MANIFEST)); then
	cp "$PROJECT_ROOT/trusty/switch-tz.xml" .repo/manifests/
	repo init -m switch-tz.xml
fi

repo sync -c --no-tags --no-use-superproject -j"$(nproc)"

echo
echo "synced to $TRUSTY_TREE"
repo manifest | awk '/revision="[0-9a-f]{40}"/ { count++ } END { print "projects pinned:", count + 0 }'
