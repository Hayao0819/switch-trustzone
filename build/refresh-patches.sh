#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Regenerate component patch files.
# Usage: refresh-patches.sh [tf-a|hekate|all]

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/env.sh"

refresh_component() {
	local -r _component=$1 _component_dir="$PROJECT_ROOT/$1"
	local _submodule=upstream _pin
	local -a _patches
	[[ $_component == tf-a ]] && _submodule=fork
	_pin=$(git -C "$PROJECT_ROOT" ls-files -s "$_component/$_submodule" | awk '{print $2}')
	[[ -n $_pin ]] || die "$_component: no recorded submodule pin"

	rm -f "$_component_dir"/patches/*.patch
	git -C "$_component_dir/$_submodule" format-patch -q --no-signature --zero-commit -o "$_component_dir/patches" "$_pin"
	_patches=("$_component_dir"/patches/*.patch)
	echo "$_component: ${#_patches[@]} patches"
}

case "${1:-all}" in
all)
	refresh_component tf-a
	refresh_component hekate
	;;
tf-a | hekate) refresh_component "$1" ;;
*) die "unknown component: $1" ;;
esac
