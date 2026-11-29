#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Download and unpack the hekate release and the switchroot Ubuntu Noble archive.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../build/env.sh"

readonly HEKATE_ZIP=hekate_ctcaer_${HEKATE_RELEASE}_Nyx_1.9.5.zip
readonly HEKATE_URL=https://github.com/CTCaer/hekate/releases/download/v$HEKATE_RELEASE/$HEKATE_ZIP
# The digest GitHub lists for the release asset.
readonly HEKATE_SHA256=e3c6613fc9e099d00683063855812a6059247da6e9d75f2caa203f9e78e5df56
readonly NOBLE_7Z=theofficialgman-ubuntu-unity-noble-$NOBLE_RELEASE-2026-05-13.7z
readonly NOBLE_URL=https://download.switchroot.org/ubuntu-noble/$NOBLE_7Z
# From https://download.switchroot.org/ubuntu-noble/hashes.txt
readonly NOBLE_SHA1=740b46dde3bff7afa0988e169e757e4891955fd1

usage() {
	cat <<-EOF
		Usage: ${0##*/}
		Download hekate $HEKATE_RELEASE and switchroot Ubuntu Noble $NOBLE_RELEASE (about 2 GiB)
		into $EMULATOR_CACHE/dl, check them, and unpack them into
		$HEKATE_RELEASE_DIR and $NOBLE_RELEASE_DIR.
		Files that are already there are kept.

		  -h  show this help
	EOF
}

download() {
	local -r _url=$1 _dst=$2 _tool=$3 _sum=$4

	if [[ ! -f $_dst ]]; then
		echo "downloading $_url"
		curl -fL --retry 3 -C - -o "$_dst.part" "$_url"
		mv "$_dst.part" "$_dst"
	fi
	echo "$_sum  $_dst" | "$_tool" -c --quiet - || die "$_dst does not match its checksum; delete it and retry"
}

unpack() {
	local -r _archive=$1 _dir=$2
	shift 2
	[[ ! -d $_dir ]] || return 0
	echo "unpacking $(basename -- "$_archive")"
	rm -rf "$_dir.part"
	mkdir "$_dir.part"
	"$@" "$_archive" "$_dir.part"
	mv "$_dir.part" "$_dir"
}

unzip_to() {
	unzip -q "$1" -d "$2"
}

un7z_to() {
	7z x -bd -o"$2" "$1" >/dev/null
}

main() {
	local _opt
	while getopts ':h' _opt; do
		case $_opt in
		h)
			usage
			exit 0
			;;
		*) usage_error "unknown option -$OPTARG" ;;
		esac
	done
	shift $((OPTIND - 1))
	(($# == 0)) || usage_error "unexpected argument: $1"

	mkdir -p "$EMULATOR_CACHE/dl"
	download "$HEKATE_URL" "$EMULATOR_CACHE/dl/$HEKATE_ZIP" sha256sum "$HEKATE_SHA256"
	unpack "$EMULATOR_CACHE/dl/$HEKATE_ZIP" "$HEKATE_RELEASE_DIR" unzip_to
	download "$NOBLE_URL" "$EMULATOR_CACHE/dl/$NOBLE_7Z" sha1sum "$NOBLE_SHA1"
	unpack "$EMULATOR_CACHE/dl/$NOBLE_7Z" "$NOBLE_RELEASE_DIR" un7z_to
	echo "$HEKATE_RELEASE_DIR"
	echo "$NOBLE_RELEASE_DIR"
}

main "$@"
