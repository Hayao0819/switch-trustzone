# SPDX-License-Identifier: MIT
#
# Shared build settings and helpers.
# shellcheck shell=bash
# The settings are read by the scripts that source this file.
# shellcheck disable=SC2034

set -eEuo pipefail
shopt -s nullglob

PROJECT_ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)

# Defaults; scripts override them from their options.
OUTPUT_DIR=$PROJECT_ROOT/build/out
TRUSTED_OS=trusty
# fork is the base verified to boot.
TFA_BASE=fork
# Empty means build natively.
CROSS_COMPILE=aarch64-unknown-linux-gnu-
HEKATE_CROSS_COMPILE=arm-none-eabi-
TRUSTY_TREE=$PROJECT_ROOT/trusty/tree
# Non-secure SHM for OP-TEE; Linux must keep it out of its memory map.
OPTEE_SHMEM_BASE=0xF0000000
OPTEE_SHMEM_SIZE=0x00200000
# Downloads for the emulator and where emulator/fetch.sh unpacks them.
EMULATOR_CACHE=$PROJECT_ROOT/emulator/build
HEKATE_RELEASE=6.5.5
HEKATE_RELEASE_DIR=$EMULATOR_CACHE/hekate-$HEKATE_RELEASE
NOBLE_RELEASE=5.1.2
NOBLE_RELEASE_DIR=$EMULATOR_CACHE/noble-$NOBLE_RELEASE

# TZDRAM_SIZE must equal hekate's TZDRAM_SIZE_CFG. BL31_SIZE is fixed by tegra_def.h.
readonly TZDRAM_BASE=0xFF800000 TZDRAM_SIZE=0x00800000 BL31_SIZE=0x40000

die() {
	echo "error: $*" >&2
	exit 1
}

usage_error() {
	echo "error: $*" >&2
	echo "Try '${0##*/} -h' for help." >&2
	exit 2
}

absolute_path() {
	if [[ $1 == /* ]]; then
		printf '%s\n' "$1"
	else
		printf '%s\n' "$PWD/$1"
	fi
}

# A prefix without a slash is looked up on PATH, so leave it alone.
absolute_prefix() {
	if [[ $1 == */* ]]; then
		absolute_path "$1"
	else
		printf '%s\n' "$1"
	fi
}

check_trusted_os() {
	case $1 in
	trusty | optee) ;;
	*) usage_error "unknown trusted OS: $1 (expected trusty or optee)" ;;
	esac
}

check_tfa_base() {
	case $1 in
	fork | upstream) ;;
	*) usage_error "unknown TF-A base: $1 (expected fork or upstream)" ;;
	esac
}

submodule_pin() {
	local _pin
	_pin=$(git -C "$PROJECT_ROOT" ls-files -s "$1" | awk '{print $2}')
	[[ -n $_pin ]] || die "$1 is not registered as a submodule"
	printf '%s\n' "$_pin"
}

# Prints the patches of a component in the order they apply: those directly in
# DIR, then one series per subdirectory in name order. Subdirectories ending in
# -fork or -upstream belong to that TF-A base only and are left out for the
# other; give BASE to choose.
patch_series() {
	local -r _dir=$1 _base=${2:-}
	local _subdir _name
	local -a _patches=("$_dir"/*.patch)
	((${#_patches[@]} == 0)) || printf '%s\n' "${_patches[@]}"
	for _subdir in "$_dir"/*/; do
		_name=$(basename -- "$_subdir")
		case $_name in
		*-fork) [[ $_base == fork ]] || continue ;;
		*-upstream) [[ $_base == upstream ]] || continue ;;
		esac
		_patches=("$_subdir"*.patch)
		((${#_patches[@]} == 0)) || printf '%s\n' "${_patches[@]}"
	done
}

# Returns 0 if the patches are the newest commits on top of the pin, 1 if the
# tree is still at the pin, and 2 if it holds anything else.
series_status() {
	local -r _tree=$1 _pin=$2
	shift 2
	local _patch _expected='' _actual

	[[ -e $_tree/.git ]] || return 1
	if [[ $(git -C "$_tree" rev-parse HEAD) == "$_pin" ]]; then
		(($# == 0)) && return 0
		return 1
	fi
	git -C "$_tree" merge-base --is-ancestor "$_pin" HEAD || return 2
	for _patch; do
		_expected+=$(git -C "$PROJECT_ROOT" mailinfo /dev/null /dev/null <"$_patch" |
			sed -n 's/^Subject: //p')$'\n'
	done
	_actual=$(git -C "$_tree" log --reverse -n "$#" --format=%s)$'\n'
	[[ $_actual == "$_expected" ]] || return 2
}

# Patches a fresh submodule, but never resets one that holds other commits.
ensure_patches() {
	local _status=0
	"$PROJECT_ROOT/build/apply-patches.sh" -c "$@" >/dev/null || _status=$?
	case $_status in
	0) ;;
	1) "$PROJECT_ROOT/build/apply-patches.sh" "$@" ;;
	*) die "the submodule for '$*' has commits outside its patch series; run build/apply-patches.sh $* to reset it" ;;
	esac
}
