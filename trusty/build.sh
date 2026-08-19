#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Build Trusty.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../build/env.sh"

TRUSTY_TREE=${TRUSTY_TREE:-$PROJECT_ROOT/trusty/tree}
[[ $TRUSTY_TREE == /* ]] || TRUSTY_TREE=$PWD/$TRUSTY_TREE
[[ -d $TRUSTY_TREE/.repo ]] || die "no Trusty tree at $TRUSTY_TREE (run trusty/sync.sh)"

TRUSTY_PROJECT_DIR=$TRUSTY_TREE/trusty/device/arm/generic-arm64/project
[[ -d $TRUSTY_PROJECT_DIR ]] || die "$TRUSTY_PROJECT_DIR missing; the sync did not complete"
cp "$PROJECT_ROOT/trusty/switch-tz-nano.mk" "$TRUSTY_PROJECT_DIR/"

# build.py needs 3.11 for StrEnum, and a pyenv shim can shadow a newer one.
if ! python3 -c 'import sys; sys.exit(sys.version_info < (3, 11))'; then
	die "python3 is $(python3 -V), need 3.11 or newer"
fi

cd "$TRUSTY_TREE"
# envsetup.sh reads unset variables, so it cannot run under `set -u`.
set +u
# shellcheck disable=SC1091
source trusty/vendor/google/aosp/scripts/envsetup.sh
set -u

# build.py only accepts projects on its own allowlist; switch-tz-nano is not.
BUILDROOT=$TRUSTY_TREE/build-root BUILDID=switch-nano \
	"$BUILDTOOLS_BINDIR/make" switch-tz-nano -f "$LKROOT/makefile" -j"$(nproc)"

mkdir -p "$OUTPUT_DIR"
cp build-root/build-switch-tz-nano/lk.bin "$OUTPUT_DIR/lk.bin"
echo "$OUTPUT_DIR/lk.bin  $(stat -c %s "$OUTPUT_DIR/lk.bin") bytes"
