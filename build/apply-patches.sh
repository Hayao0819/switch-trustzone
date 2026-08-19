#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Apply component patches.
# Usage: apply-patches.sh [tf-a|hekate|all]

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/env.sh"

apply_component() {
	local -r _component=$1 _component_dir="$PROJECT_ROOT/$1"
	local _pin _patch
	if [[ $_component == tf-a ]]; then
		"$PROJECT_ROOT/tf-a/assemble.sh"
		return
	fi
	[[ -e $_component_dir/upstream/.git ]] || die "$_component/upstream is not checked out (git submodule update --init)"
	_pin=$(git -C "$PROJECT_ROOT" ls-files -s "$_component/upstream" | awk '{print $2}')
	[[ -n $_pin ]] || die "$_component/upstream is not registered as a submodule"

	git -C "$_component_dir/upstream" checkout -q -B switch-tz "$_pin"
	for _patch in "$_component_dir"/patches/*.patch; do
		git -C "$_component_dir/upstream" am -q "$_patch" ||
			die "$_component: $(basename "$_patch") failed to apply"
	done
	echo "$_component: applied onto ${_pin:0:12}"
}

case "${1:-all}" in
all)
	apply_component tf-a
	apply_component hekate
	;;
tf-a | hekate) apply_component "$1" ;;
*) die "unknown component: $1" ;;
esac
