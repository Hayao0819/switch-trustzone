#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Install build artifacts to an SD card.
# Usage: install-sd.sh <sd-mount-point> [entry-name] [template-entry]

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/env.sh"

WORK_DIR=
declare -a WRITTEN_PATHS=()

finish() {
	local -r _exit_status=$?
	[[ -z $WORK_DIR ]] || rm -rf -- "$WORK_DIR"
	if ((_exit_status != 0 && ${#WRITTEN_PATHS[@]} > 0)); then
		echo 'stopped after writing:' >&2
		printf '  %s\n' "${WRITTEN_PATHS[@]}" >&2
	fi
	return "$_exit_status"
}

validate_entry_name() {
	local -r _entry_name=$1
	case $_entry_name in
	'' | . | .. | -* | *[!A-Za-z0-9._-]*) die "invalid entry name: $_entry_name" ;;
	esac
}

require_plain_dir() {
	local -r _path=$1
	[[ -d $_path ]] || die "$_path is not a directory"
	[[ ! -L $_path ]] || die "$_path must not be a symbolic link"
}

require_plain_file() {
	local -r _path=$1
	[[ -f $_path ]] || die "$_path is missing or is not a regular file"
	[[ ! -L $_path ]] || die "$_path must not be a symbolic link"
}

direct_md5() {
	local -r _path=$1
	dd if="$_path" iflag=direct status=none | md5sum | cut -d' ' -f1
}

install_file() {
	local -r _mount_point=$1 _source=$2 _destination=$3
	local _destination_dir _expected_md5 _actual_md5
	local _backup_expected_md5 _backup_actual_md5

	_destination_dir=$(dirname "$_destination")
	[[ ! -L $_destination ]] || die "$_destination must not be a symbolic link"
	[[ ! -e $_destination ]] || require_plain_file "$_destination"
	[[ ! -L $_destination.bak ]] || die "$_destination.bak must not be a symbolic link"
	[[ ! -e $_destination.bak ]] || require_plain_file "$_destination.bak"
	[[ ! -e $_destination_dir ]] || require_plain_dir "$_destination_dir"

	_expected_md5=$(md5sum "$_source" | cut -d' ' -f1)
	mkdir -p "$_destination_dir"
	require_plain_dir "$_destination_dir"

	if [[ -f $_destination && ! -f $_destination.bak ]]; then
		_backup_expected_md5=$(md5sum "$_destination" | cut -d' ' -f1)
		cp -p "$_destination" "$_destination.bak"
		sync
		_backup_actual_md5=$(direct_md5 "$_destination.bak") ||
			die "$_destination.bak could not be read back with O_DIRECT"
		[[ $_backup_expected_md5 == "$_backup_actual_md5" ]] ||
			die "$_destination.bak read back as $_backup_actual_md5, expected $_backup_expected_md5"
		WRITTEN_PATHS+=("${_destination#"$_mount_point"/}.bak (backup)")
	fi

	cp "$_source" "$_destination"
	sync
	_actual_md5=$(direct_md5 "$_destination") ||
		die "$_destination could not be read back with O_DIRECT"
	[[ $_expected_md5 == "$_actual_md5" ]] ||
		die "$_destination read back as $_actual_md5, expected $_expected_md5"
	WRITTEN_PATHS+=("${_destination#"$_mount_point"/}")
	printf '  %-46s %s\n' "${_destination#"$_mount_point"/}" "$_expected_md5"
}

find_template() {
	local -r _mount_point=$1
	local _candidate
	for _candidate in "$_mount_point"/switchroot/*/; do
		[[ ! -L $_candidate && -f $_candidate/uImage && ! -L $_candidate/uImage ]] || continue
		basename "$_candidate"
		return
	done
}

clone_entry() {
	local -r _mount_point=$1 _entry_name=$2 _destination=$4
	local _template_name=$3 _template_dir _source _filename
	local -a _required_files=(bl33.bin boot.scr uImage initramfs nx-plat.dtimg)

	[[ ! -L $_destination ]] || die "$_destination must not be a symbolic link"
	if [[ -d $_destination ]]; then
		return 0
	fi
	[[ -n $_template_name ]] || _template_name=$(find_template "$_mount_point" || true)
	[[ -n $_template_name ]] || die 'no entry to clone from; pass one as the third argument'
	validate_entry_name "$_template_name"
	_template_dir=$_mount_point/switchroot/$_template_name
	require_plain_dir "$_template_dir"
	for _filename in "${_required_files[@]}"; do
		require_plain_file "$_template_dir/$_filename"
	done
	if find "$_template_dir" -mindepth 1 -maxdepth 1 -type l -print -quit | grep -q .; then
		die "template $_template_name contains a symbolic link"
	fi

	echo "cloning $_template_name -> $_entry_name"
	mkdir -p "$_destination"
	require_plain_dir "$_destination"
	WRITTEN_PATHS+=("switchroot/$_entry_name/ (created from $_template_name)")
	for _source in "$_template_dir"/*; do
		_filename=$(basename "$_source")
		case $_filename in bl31.bin | bl31.bin.*) continue ;; esac
		require_plain_file "$_source"
		install_file "$_mount_point" "$_source" "$_destination/$_filename"
	done
}

install_configs() {
	local -r _mount_point=$1 _entry_name=$2
	local -r _entry_config=$_mount_point/bootloader/ini-tz/L4T-$_entry_name.ini
	local -r _main_config=$_mount_point/bootloader/hekate_ipl-tz.ini

	mkdir -p "$_mount_point/bootloader/ini-tz"
	[[ ! -L $_entry_config ]] || die "$_entry_config must not be a symbolic link"
	[[ ! -e $_entry_config ]] || require_plain_file "$_entry_config"
	if [[ ! -f $_entry_config ]]; then
		cat >"$WORK_DIR/entry.ini" <<-EOF
			[L4T Ubuntu ($_entry_name)]
			l4t=1
			boot_prefixes=/switchroot/$_entry_name/
			id=SWR-JAM
			r2p_action=self
		EOF
		install_file "$_mount_point" "$WORK_DIR/entry.ini" "$_entry_config"
	fi

	[[ ! -L $_main_config ]] || die "$_main_config must not be a symbolic link"
	[[ ! -e $_main_config ]] || require_plain_file "$_main_config"
	if [[ ! -f $_main_config ]]; then
		# autoboot indexes ini-tz from 1, and this writes one entry there.
		printf '[config]\nautoboot=1\nautoboot_list=1\nbootwait=3\nverification=1\n' \
			>"$WORK_DIR/hekate_ipl.ini"
		install_file "$_mount_point" "$WORK_DIR/hekate_ipl.ini" "$_main_config"
	fi
}

validate_sd_card() {
	local -r _mount_point=$1
	local _path

	[[ $_mount_point != / ]] || die 'refusing to use / as the SD mount point'
	[[ -w $_mount_point ]] || die "$_mount_point is not writable"
	require_plain_dir "$_mount_point/bootloader"
	require_plain_dir "$_mount_point/bootloader/ini"
	require_plain_file "$_mount_point/bootloader/update.bin"
	require_plain_dir "$_mount_point/switchroot"
	for _path in "$_mount_point/bootloader/payloads" "$_mount_point/bootloader/ini-tz"; do
		[[ ! -e $_path ]] || require_plain_dir "$_path"
	done
}

print_summary() {
	local -r _mount_point=$1
	echo
	echo 'stock paths:'
	printf '  %-46s %s\n' bootloader/update.bin \
		"$(md5sum "$_mount_point/bootloader/update.bin" | cut -c1-32)"
	printf '  %-46s %s\n' bootloader/ini/ \
		"$(find "$_mount_point/bootloader/ini" -maxdepth 1 -name '*.ini' -printf '%f ')"
	echo
	echo 'Boot from the stock menu: Payloads -> hekate-8m.bin.'
	echo 'Reboot-to-payload uses the hekate copy stored in eMMC.'
}

main() {
	local _mount_point=${1:-}
	local -r _entry_name=${2:-ubuntu-jammy-repo} _template_name=${3:-}
	local -r _combined_image=$OUTPUT_DIR/bl31-trusty.bin
	local -r _hekate_image=$OUTPUT_DIR/hekate.bin
	local _entry_dir

	[[ -n $_mount_point ]] || die "usage: $0 <sd-mount-point> [entry-name] [template-entry]"
	validate_entry_name "$_entry_name"
	[[ -z $_template_name ]] || validate_entry_name "$_template_name"
	mountpoint -q "$_mount_point" || die "$_mount_point is not a mount point"
	_mount_point=$(realpath -e -- "$_mount_point")
	validate_sd_card "$_mount_point"
	require_plain_file "$_combined_image"
	require_plain_file "$_hekate_image"

	WORK_DIR=$(mktemp -d)
	trap finish EXIT
	_entry_dir=$_mount_point/switchroot/$_entry_name
	clone_entry "$_mount_point" "$_entry_name" "$_template_name" "$_entry_dir"
	require_plain_dir "$_entry_dir"

	echo "installing to $_mount_point"
	install_file "$_mount_point" "$_combined_image" "$_entry_dir/bl31.bin"
	install_file "$_mount_point" "$_hekate_image" "$_mount_point/bootloader/payloads/hekate-8m.bin"
	install_configs "$_mount_point" "$_entry_name"
	sync
	print_summary "$_mount_point"
}

main "$@"
