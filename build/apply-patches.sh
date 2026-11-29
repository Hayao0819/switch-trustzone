#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Apply component patches.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/env.sh"

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-b BASE] [-c] [COMPONENT...]
		Check out each component's submodule pin and apply its patches.
		COMPONENT is tf-a, hekate, optee, linux or emulator; the default is all of them.

		  -b BASE  TF-A tree: fork or upstream (default: $TFA_BASE)
		  -c       only check; exit 0 if applied, 1 if at the pin, 2 otherwise
		  -h       show this help
	EOF
}

# linux is the L4T kernel under optee/linux; the others keep their tree in upstream/.
component_tree() {
	if [[ $1 == linux ]]; then
		printf '%s\n' optee/linux/kernel-4.9
	else
		printf '%s\n' "$1/upstream"
	fi
}

component_patches() {
	if [[ $1 == linux ]]; then
		printf '%s\n' "$PROJECT_ROOT/optee/linux/patches"
	else
		printf '%s\n' "$PROJECT_ROOT/$1/patches"
	fi
}

check_component() {
	local -r _component=$1
	local _status=0 _pin _tree
	local -a _patches

	if [[ $_component == tf-a ]]; then
		"$PROJECT_ROOT/tf-a/assemble.sh" -b "$TFA_BASE" -c || _status=$?
	elif [[ $_component == emulator ]]; then
		"$PROJECT_ROOT/emulator/assemble.sh" -c || _status=$?
	else
		_tree=$(component_tree "$_component")
		_pin=$(submodule_pin "$_tree")
		mapfile -t _patches < <(patch_series "$(component_patches "$_component")")
		series_status "$PROJECT_ROOT/$_tree" "$_pin" "${_patches[@]}" ||
			_status=$?
	fi
	case $_status in
	0) echo "$_component: applied" ;;
	1) echo "$_component: at the submodule pin" ;;
	*) echo "$_component: holds commits outside the patch series" ;;
	esac
	return "$_status"
}

apply_component() {
	local -r _component=$1
	local _pin _patch _tree
	local -a _patches
	if [[ $_component == tf-a ]]; then
		"$PROJECT_ROOT/tf-a/assemble.sh" -b "$TFA_BASE"
		return
	fi
	if [[ $_component == emulator ]]; then
		"$PROJECT_ROOT/emulator/assemble.sh"
		return
	fi
	_tree=$(component_tree "$_component")
	[[ -e $PROJECT_ROOT/$_tree/.git ]] || die "$_tree is not checked out (git submodule update --init)"
	_pin=$(submodule_pin "$_tree")

	git -C "$PROJECT_ROOT/$_tree" checkout -q -B switch-tz "$_pin"
	mapfile -t _patches < <(patch_series "$(component_patches "$_component")")
	for _patch in "${_patches[@]}"; do
		git -C "$PROJECT_ROOT/$_tree" am -q "$_patch" ||
			die "$_component: $(basename "$_patch") failed to apply"
	done
	echo "$_component: applied onto ${_pin:0:12}"
}

main() {
	local _opt _component _check_only=0 _status=0 _worst=0
	while getopts ':b:ch' _opt; do
		case $_opt in
		b) TFA_BASE=$OPTARG ;;
		c) _check_only=1 ;;
		h)
			usage
			exit 0
			;;
		:) usage_error "option -$OPTARG needs an argument" ;;
		*) usage_error "unknown option -$OPTARG" ;;
		esac
	done
	shift $((OPTIND - 1))
	check_tfa_base "$TFA_BASE"
	(($#)) || set -- tf-a hekate optee linux emulator

	for _component; do
		case $_component in
		tf-a | hekate | optee | linux | emulator) ;;
		*) usage_error "unknown component: $_component" ;;
		esac
	done
	for _component; do
		if ((_check_only)); then
			_status=0
			check_component "$_component" || _status=$?
			((_status <= _worst)) || _worst=$_status
		else
			apply_component "$_component"
		fi
	done
	return "$_worst"
}

main "$@"
