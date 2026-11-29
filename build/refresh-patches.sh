#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Regenerate component patch files.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/env.sh"

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-b BASE] [-d SUBDIR] [COMPONENT...]
		Replace a component's patch files with the commits on top of its pin.
		COMPONENT is tf-a, hekate, optee, linux or emulator; the default is all of them.
		A commit goes to the subdirectory that already holds a patch with its
		subject; subdirectories that get no commit are left as they are. A component
		without patches gets them directly in its patch directory. The
		emulator series starts after the merge of emulator/fork. TF-A writes its
		-upstream subdirectories from tf-a/upstream, skipping the commits replayed
		from the fork, and the others from tf-a/fork.

		  -b BASE    TF-A tree to read: fork or upstream (default: $TFA_BASE)
		  -d SUBDIR  subdirectory for commits whose subject has no patch yet
		  -h         show this help
	EOF
}

subject_of() {
	git -C "$PROJECT_ROOT" mailinfo /dev/null /dev/null <"$1" | sed -n 's/^Subject: //p'
}

refresh_component() {
	local -r _component=$1
	local _new_subdir=$2
	local _tree=$1/upstream _patch_dir=$PROJECT_ROOT/$1/patches _pin _commit _subject _patch _subdir _i
	local -A _subdir_of=() _count=()
	local -a _commits=() _subdirs=() _patches
	case $_component in
	tf-a) _tree=tf-a/$TFA_BASE ;;
	linux)
		_tree=optee/linux/kernel-4.9
		_patch_dir=$PROJECT_ROOT/optee/linux/patches
		;;
	esac
	_pin=$(submodule_pin "$_tree")
	[[ $_component != emulator ]] || _pin=$(git -C "$PROJECT_ROOT/$_tree" rev-list --merges -1 HEAD)

	for _patch in "$_patch_dir"/*.patch "$_patch_dir"/*/*.patch; do
		_subdir=$(dirname -- "$_patch")
		_subdir=${_subdir#"$_patch_dir"}
		_subdir_of[$(subject_of "$_patch")]=${_subdir:-/}
	done
	# Without any series yet, a new commit goes directly into the patch directory.
	[[ -n $_new_subdir || ${#_subdir_of[@]} -gt 0 ]] || _new_subdir=/
	while IFS= read -r _commit; do
		if git -C "$PROJECT_ROOT/$_tree" log -1 --format=%b "$_commit" | grep -q '^(cherry picked from commit'; then
			continue
		fi
		_subject=$(git -C "$PROJECT_ROOT/$_tree" log -1 --format=%s "$_commit")
		_subdir=${_subdir_of[$_subject]:-$_new_subdir}
		[[ -n $_subdir ]] || die "$_component: no patch has the subject '$_subject'; choose its subdirectory with -d"
		# Shared TF-A patches are written from the fork, the -upstream ones from upstream.
		if [[ $_component == tf-a ]]; then
			if [[ $TFA_BASE == upstream && $_subdir != *-upstream ]] ||
				[[ $TFA_BASE == fork && $_subdir == *-upstream ]]; then
				continue
			fi
		fi
		_commits+=("$_commit")
		_subdirs+=("$_subdir")
		_count[$_subdir]=0
	done < <(git -C "$PROJECT_ROOT/$_tree" rev-list --reverse "$_pin..HEAD")

	for _subdir in "${!_count[@]}"; do
		mkdir -p "$_patch_dir$_subdir"
		rm -f "$_patch_dir$_subdir"/*.patch
	done
	for ((_i = 0; _i < ${#_commits[@]}; _i++)); do
		_subdir=${_subdirs[_i]}
		_count[$_subdir]=$((_count[$_subdir] + 1))
		git -C "$PROJECT_ROOT/$_tree" format-patch -1 -q --no-signature --zero-commit \
			--start-number "${_count[$_subdir]}" -o "$_patch_dir$_subdir" "${_commits[_i]}"
	done
	_patches=("$_patch_dir"/*.patch "$_patch_dir"/*/*.patch)
	echo "$_component: ${#_commits[@]} commits written, ${#_patches[@]} patches in ${_patch_dir#"$PROJECT_ROOT"/}"
}

main() {
	local _opt _component _new_subdir=''
	while getopts ':b:d:h' _opt; do
		case $_opt in
		b) TFA_BASE=$OPTARG ;;
		d) _new_subdir=/$OPTARG ;;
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
	[[ -z $_new_subdir || $_new_subdir =~ ^/[A-Za-z0-9_-][A-Za-z0-9._-]*$ ]] || usage_error "bad subdirectory: ${_new_subdir#/}"
	(($#)) || set -- tf-a hekate optee linux emulator

	for _component; do
		case $_component in
		tf-a | hekate | optee | linux | emulator) ;;
		*) usage_error "unknown component: $_component" ;;
		esac
	done
	for _component; do
		refresh_component "$_component" "$_new_subdir"
	done
}

main "$@"
