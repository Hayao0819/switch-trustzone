#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Install build artifacts to an SD card.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/env.sh"

WORK_DIR=
MANIFEST=
RECORD_SCOPE=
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

# uninstall-sd.sh undoes these records in reverse order. Paths on the root
# file system rather than the SD card carry the root- prefix.
record() {
	printf '%s%s\t%s\n' "$RECORD_SCOPE" "$1" "$2" >>"$MANIFEST"
	sync
}

make_dir() {
	local -r _mount_point=$1 _dir=$2
	[[ ! -e $_dir ]] || return 0
	make_dir "$_mount_point" "$(dirname "$_dir")"
	mkdir "$_dir"
	record mkdir "${_dir#"$_mount_point"/}"
}

install_file() {
	local -r _mount_point=$1 _source=$2 _destination=$3
	local _destination_dir _expected_md5 _actual_md5
	local _backup_expected_md5 _backup_actual_md5 _created=0

	_destination_dir=$(dirname "$_destination")
	[[ ! -L $_destination ]] || die "$_destination must not be a symbolic link"
	[[ ! -e $_destination ]] || require_plain_file "$_destination"
	[[ ! -L $_destination.bak ]] || die "$_destination.bak must not be a symbolic link"
	[[ ! -e $_destination.bak ]] || require_plain_file "$_destination.bak"
	[[ ! -e $_destination_dir ]] || require_plain_dir "$_destination_dir"

	_expected_md5=$(md5sum "$_source" | cut -d' ' -f1)
	make_dir "$_mount_point" "$_destination_dir"
	require_plain_dir "$_destination_dir"
	[[ -e $_destination ]] || _created=1

	if [[ -f $_destination && ! -f $_destination.bak ]]; then
		_backup_expected_md5=$(md5sum "$_destination" | cut -d' ' -f1)
		cp -p "$_destination" "$_destination.bak"
		sync
		_backup_actual_md5=$(direct_md5 "$_destination.bak") ||
			die "$_destination.bak could not be read back with O_DIRECT"
		[[ $_backup_expected_md5 == "$_backup_actual_md5" ]] ||
			die "$_destination.bak read back as $_backup_actual_md5, expected $_backup_expected_md5"
		record replaced "${_destination#"$_mount_point"/}"
		WRITTEN_PATHS+=("${_destination#"$_mount_point"/}.bak (backup)")
	fi

	((_created == 0)) || record created "${_destination#"$_mount_point"/}"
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

# Prints the root label of the switchroot entry that boots from switchroot/NAME/.
template_root_id() {
	local -r _mount_point=$1 _template_name=$2
	local _ini
	for _ini in "$_mount_point"/bootloader/ini/*.ini; do
		grep -qx "boot_prefixes=/switchroot/$_template_name/" "$_ini" || continue
		sed -n 's/^id=\([A-Za-z0-9_-]*\)$/\1/p' "$_ini" | head -n 1
		return
	done
}

clone_entry() {
	local -r _mount_point=$1 _entry_name=$2 _destination=$4
	local _template_name=$3 _template_dir _relative _filename
	local -a _required_files=(bl33.bin boot.scr uImage initramfs nx-plat.dtimg)

	[[ ! -L $_destination ]] || die "$_destination must not be a symbolic link"
	if [[ -d $_destination ]]; then
		return 0
	fi
	[[ -n $_template_name ]] || _template_name=$(find_template "$_mount_point" || true)
	[[ -n $_template_name ]] || die 'no entry to clone from; name one with -f'
	validate_entry_name "$_template_name"
	_template_dir=$_mount_point/switchroot/$_template_name
	require_plain_dir "$_template_dir"
	for _filename in "${_required_files[@]}"; do
		require_plain_file "$_template_dir/$_filename"
	done
	if find "$_template_dir" -mindepth 1 -type l -print -quit | grep -q .; then
		die "template $_template_name contains a symbolic link"
	fi

	echo "cloning $_template_name -> $_entry_name"
	mkdir -p "$_destination"
	require_plain_dir "$_destination"
	record cloned "switchroot/$_entry_name"
	WRITTEN_PATHS+=("switchroot/$_entry_name/ (created from $_template_name)")
	while IFS= read -r -d '' _relative; do
		case $_relative in bl31.bin | bl31.bin.* | *.bak) continue ;; esac
		install_file "$_mount_point" "$_template_dir/$_relative" "$_destination/$_relative"
	done < <(cd "$_template_dir" && find . -type f -printf '%P\0' | sort -z)
}

install_configs() {
	local -r _mount_point=$1 _entry_name=$2 _root_id=$3
	local -r _entry_config=$_mount_point/bootloader/ini-tz/L4T-$_entry_name.ini
	local -r _main_config=$_mount_point/bootloader/hekate_ipl-tz.ini

	make_dir "$_mount_point" "$_mount_point/bootloader/ini-tz"
	[[ ! -L $_entry_config ]] || die "$_entry_config must not be a symbolic link"
	[[ ! -e $_entry_config ]] || require_plain_file "$_entry_config"
	if [[ ! -f $_entry_config ]]; then
		cat >"$WORK_DIR/entry.ini" <<-EOF
			[L4T Ubuntu ($_entry_name)]
			l4t=1
			boot_prefixes=/switchroot/$_entry_name/
			id=$_root_id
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

# hekate ends a section at the first blank line, so a new key goes right after the header.
enable_overlay() {
	local -r _mount_point=$1 _entry_name=$2 _overlay=$3
	local -r _entry_config=$_mount_point/bootloader/ini-tz/L4T-$_entry_name.ini

	if grep -q '^dtb_overlays=' "$_entry_config"; then
		! grep -Eq "^dtb_overlays=(.* )?$_overlay( .*)?\$" "$_entry_config" || return 0
		sed -E "s/^dtb_overlays=(.+)\$/& $_overlay/; s/^dtb_overlays=\$/&$_overlay/" \
			"$_entry_config" >"$WORK_DIR/overlay.ini"
	else
		awk -v line="dtb_overlays=$_overlay" '{ print } /^\[/ && !done { print line; done = 1 }' \
			"$_entry_config" >"$WORK_DIR/overlay.ini"
	fi
	install_file "$_mount_point" "$WORK_DIR/overlay.ini" "$_entry_config"
}

# The modules keep the stock kernel's version, so they replace the stock ones
# for every entry that boots this root file system.
install_kernel() {
	local -r _mount_point=$1 _entry_dir=$2 _root=$3
	local _path

	install_file "$_mount_point" "$OUTPUT_DIR/uImage" "$_entry_dir/uImage"
	mkdir "$WORK_DIR/modules"
	tar -xzf "$OUTPUT_DIR/linux-modules.tar.gz" -C "$WORK_DIR/modules"
	echo "installing modules to $_root"
	RECORD_SCOPE=root-
	while IFS= read -r -d '' _path; do
		install_file "$_root" "$WORK_DIR/modules/$_path" "$_root/usr/lib/$_path"
	done < <(cd "$WORK_DIR/modules" && find modules -type f -print0 | sort -z)
	RECORD_SCOPE=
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
	echo 'build/uninstall-sd.sh undoes this installation.'
}

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-t OS] [-e NAME] [-f NAME] [-i ID] [-o DIR] [-k ROOT] [-s] MOUNT
		Install bl31-OS.bin, the hekate payload and its Nyx to the SD card mounted at MOUNT.
		With optee, also install optee.dtbo and turn it on in the entry.

		  -t OS    trusted OS image to install: trusty or optee (default: $TRUSTED_OS)
		  -e NAME  switchroot entry to create or update (default: ubuntu-jammy-repo)
		  -f NAME  existing entry to clone from (default: the first with a uImage)
		  -i ID    root partition label for a new entry (default: the label of
		           the template's entry, or SWR-JAM)
		  -o DIR   directory holding the build output (default: $OUTPUT_DIR)
		  -k ROOT  also install the kernel from optee/linux/build.sh: uImage to the
		           entry and the modules to the root file system mounted at ROOT
		  -s       MOUNT and ROOT are directories staging the contents, not mounts
		  -h       show this help
	EOF
}

main() {
	local _opt _mount_point _entry_name=ubuntu-jammy-repo _template_name='' _root_id='' _staging=0 _root=''
	local _combined_image _hekate_image _nyx_image _entry_dir
	while getopts ':t:e:f:i:o:k:sh' _opt; do
		case $_opt in
		t) TRUSTED_OS=$OPTARG ;;
		e) _entry_name=$OPTARG ;;
		f) _template_name=$OPTARG ;;
		i) _root_id=$OPTARG ;;
		o) OUTPUT_DIR=$(absolute_path "$OPTARG") ;;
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
	check_trusted_os "$TRUSTED_OS"
	[[ -z $_root || $TRUSTED_OS == optee ]] || usage_error "-k needs -t optee"
	_mount_point=$1
	_combined_image=$OUTPUT_DIR/bl31-$TRUSTED_OS.bin
	_hekate_image=$OUTPUT_DIR/hekate.bin
	_nyx_image=$OUTPUT_DIR/nyx-tz.bin

	validate_entry_name "$_entry_name"
	[[ -z $_template_name ]] || validate_entry_name "$_template_name"
	[[ -z $_root_id || $_root_id =~ ^[A-Za-z0-9_-]+$ ]] || usage_error "bad root label: $_root_id"
	((_staging)) || mountpoint -q "$_mount_point" || die "$_mount_point is not a mount point"
	_mount_point=$(realpath -e -- "$_mount_point")
	validate_sd_card "$_mount_point"
	require_plain_file "$_combined_image"
	require_plain_file "$_hekate_image"
	require_plain_file "$_nyx_image"
	[[ $TRUSTED_OS != optee ]] || require_plain_file "$OUTPUT_DIR/optee.dtbo"
	if [[ -n $_root ]]; then
		((_staging)) || mountpoint -q "$_root" || die "$_root is not a mount point"
		_root=$(realpath -e -- "$_root")
		require_plain_dir "$_root/usr/lib/modules"
		require_plain_file "$OUTPUT_DIR/uImage"
		require_plain_file "$OUTPUT_DIR/linux-modules.tar.gz"
	fi

	WORK_DIR=$(mktemp -d)
	trap finish EXIT
	MANIFEST=$_mount_point/bootloader/install-sd.log
	[[ ! -L $MANIFEST ]] || die "$MANIFEST must not be a symbolic link"
	_entry_dir=$_mount_point/switchroot/$_entry_name
	[[ -n $_template_name ]] || _template_name=$(find_template "$_mount_point" || true)
	if [[ -z $_root_id && -n $_template_name ]]; then
		_root_id=$(template_root_id "$_mount_point" "$_template_name")
	fi
	[[ -n $_root_id ]] || _root_id=SWR-JAM
	clone_entry "$_mount_point" "$_entry_name" "$_template_name" "$_entry_dir"
	require_plain_dir "$_entry_dir"

	echo "installing to $_mount_point"
	install_file "$_mount_point" "$_combined_image" "$_entry_dir/bl31.bin"
	install_file "$_mount_point" "$_hekate_image" "$_mount_point/bootloader/payloads/hekate-8m.bin"
	install_file "$_mount_point" "$_nyx_image" "$_mount_point/bootloader/sys/nyx-tz.bin"
	install_configs "$_mount_point" "$_entry_name" "$_root_id"
	if [[ $TRUSTED_OS == optee ]]; then
		install_file "$_mount_point" "$OUTPUT_DIR/optee.dtbo" "$_entry_dir/overlays/optee.dtbo"
		enable_overlay "$_mount_point" "$_entry_name" optee
	fi
	[[ -z $_root ]] || install_kernel "$_mount_point" "$_entry_dir" "$_root"
	sync
	print_summary "$_mount_point"
}

main "$@"
