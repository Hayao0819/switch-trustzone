#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Build all firmware images.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/env.sh"

mkdir -p "$OUTPUT_DIR"

"$PROJECT_ROOT/trusty/build.sh"
"$PROJECT_ROOT/tf-a/build.sh"
"$PROJECT_ROOT/build/mkimage.sh"

"$PROJECT_ROOT/hekate/build.sh"

echo
echo "artifacts in $OUTPUT_DIR:"
md5sum "$OUTPUT_DIR"/*.bin
