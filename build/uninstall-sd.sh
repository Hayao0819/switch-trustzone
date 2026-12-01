#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Undo build/install-sd.sh on an SD card.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/env.sh"

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-n] [-k ROOT] [-s] MOUNT
		Put back the files build/install-sd.sh replaced on the SD card mounted at
		MOUNT, and remove the ones it added, following bootloader/install-sd.log.

		  -n       print what would be done and change nothing
		  -k ROOT  the root file system the kernel modules went to, if install-sd.sh
		           was given -k
		  -s       MOUNT and ROOT are directories staging the contents, not mounts
		  -h       show this help
	EOF
}

check_relative() {
	case $1 in
	'' | /* | ../* | */../* | */.. | ..) die "bad path in the install log: $1" ;;
	esac
}

undo() {
	local -r _base=$1 _action=$2 _relative=$3 _dry_run=$4
	local -r _path=$_base/$_relative

	check_relative "$_relative"
	[[ ! -L $_path ]] || die "$_path must not be a symbolic link"
	case $_action in
	replaced)
		[[ -f $_path.bak && ! -L $_path.bak ]] || die "no backup to restore: $_relative.bak"
		echo "restore $_relative"
		((_dry_run)) || mv -f -- "$_path.bak" "$_path"
		;;
	created)
		[[ -e $_path ]] || return 0
		echo "remove  $_relative"
		((_dry_run)) || rm -f -- "$_path"
		;;
	cloned)
		[[ -e $_path ]] || return 0
		[[ -d $_path ]] || die "$_path is not a directory"
		echo "remove  $_relative/"
		((_dry_run)) || rm -rf -- "$_path"
		;;
	mkdir)
		# Leave a directory that something else has put files in since.
		[[ -d $_path ]] || return 0
		echo "remove  $_relative/ if empty"
		((_dry_run)) || rmdir -- "$_path" 2>/dev/null || true
		;;
	*) die "unknown action in the install log: $_action" ;;
	esac
}

main() {
	local _opt _mount_point _root='' _log _action _relative _staging=0 _dry_run=0 _i
	local -a _actions=() _paths=()
	while getopts ':nk:sh' _opt; do
		case $_opt in
		n) _dry_run=1 ;;
		k) _root=$OPTARG ;;
		s) _staging=1 ;;
		h)
			usage
			exit 0
			;;
		:) usage_error "option -$OPTARG needs an argument" ;;
		*) usage_error "unknown option -$OPTARG" ;;
		esac
	done
	shift $((OPTIND - 1))
	(($# == 1)) || usage_error "expected one SD mount point"
	_mount_point=$1
	((_staging)) || mountpoint -q "$_mount_point" || die "$_mount_point is not a mount point"
	_mount_point=$(realpath -e -- "$_mount_point")
	_log=$_mount_point/bootloader/install-sd.log
	[[ -f $_log && ! -L $_log ]] || die "no $_log; nothing was installed by build/install-sd.sh, or it predates the log"

	while IFS=$'\t' read -r _action _relative; do
		_actions+=("$_action")
		_paths+=("$_relative")
	done <"$_log"
	if printf '%s\n' "${_actions[@]}" | grep -q '^root-'; then
		[[ -n $_root ]] || die "the kernel modules were installed too; give their root file system with -k"
		((_staging)) || mountpoint -q "$_root" || die "$_root is not a mount point"
		_root=$(realpath -e -- "$_root")
	fi
	for ((_i = ${#_actions[@]} - 1; _i >= 0; _i--)); do
		case ${_actions[_i]} in
		root-*) undo "$_root" "${_actions[_i]#root-}" "${_paths[_i]}" "$_dry_run" ;;
		*) undo "$_mount_point" "${_actions[_i]}" "${_paths[_i]}" "$_dry_run" ;;
		esac
	done
	((_dry_run)) && return 0
	rm -f -- "$_log"
	sync
	echo
	echo 'Cold boot from the first-stage hekate payload.'
}

main "$@"
