#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Boot L4T Ubuntu with Trusty on the emulator; see emulator/start.sh -h for the options.

set -eEuo pipefail

exec "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../emulator/start.sh" -t trusty "$@"
