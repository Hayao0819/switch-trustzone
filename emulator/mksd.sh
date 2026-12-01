#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Build an SD card image that boots switchroot L4T Ubuntu through hekate.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../build/env.sh"

readonly FAT_START_MIB=1 FAT_SIZE_MIB=512 ROOT_SLACK_MIB=4096 DISTRO=ubuntu-noble INI=L4T-noble.ini

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-k DIR] [-n DIR] [-t OS] [-l] [-g] [-u NAME] [-O NAME] [-b DIR]
		                [-o FILE]
		Make an MBR image with a FAT32 boot partition holding hekate and the
		switchroot boot files, and the switchroot root file system after it.

		  -k DIR   unpacked hekate release (default: $HEKATE_RELEASE_DIR)
		  -n DIR   unpacked switchroot Ubuntu Noble archive
		           (default: $NOBLE_RELEASE_DIR)
		  -t OS    also install this repository's hekate and bl31-OS.bin with
		           build/install-sd.sh, and autoboot them from the release hekate;
		           optee also adds optee.dtbo
		  -l       replace the kernel and modules with the optee/linux/build.sh build
		  -g       boot without the GPU: skip nvgpu, run Xorg on fbdev and render
		           OpenGL with llvmpipe on the CPU
		  -u NAME  create user NAME with password NAME, log it in, and skip the
		           first-boot setup
		  -O NAME  add the DT overlay NAME.dtbo from the build output to the L4T entries
		  -b DIR   build output holding bl31-OS.bin, hekate.bin, the kernel and
		           the overlays (default: $OUTPUT_DIR)
		  -o FILE  output image (default: DIR/sd.img)
		  -h       show this help
	EOF
}

# hekate ends a section at the first blank line, so the keys go right after the header.
write_entry() {
	local -r _header=$1 _body=$2 _dst=$3 _gpuless=$4 _overlays=$5
	{
		echo "$_header"
		echo uart_port=1
		echo earlycon=1
		echo "dtb_overlays=$_overlays"
		((_gpuless)) && echo bootargs_extra=module_blacklist=nvgpu
		sed '/^$/d' <<<"$_body"
	} >"$_dst"
}

add_overlays() {
	local -r _entry_dir=$1 _work=$2
	shift 2
	mkdir -p "$_entry_dir/overlays"
	cp "$_work/emu.dtbo" "$@" "$_entry_dir/overlays/"
}

stage() {
	local -r _stage=$1 _hekate=$2 _noble=$3 _os=$4 _gpuless=$5 _work=$6 _kernel=$7
	shift 7
	local -r _ini=$_noble/bootloader/ini/$INI
	local _overlays=emu _extra _entry
	local -a _extra_dtbos=("$@")

	for _extra in "${_extra_dtbos[@]}"; do
		_overlays+=" $(basename -- "$_extra" .dtbo)"
	done
	dtc -q -@ -I dts -O dtb -o "$_work/emu.dtbo" "$PROJECT_ROOT/emulator/overlays/emu.dts"

	cp -r "$_hekate/bootloader" "$_stage/"
	mkdir -p "$_stage/switchroot"
	cp -r "$_noble/switchroot/$DISTRO" "$_stage/switchroot/"
	write_entry "$(head -n 1 "$_ini")" "$(tail -n +2 "$_ini")" \
		"$_stage/bootloader/ini/$INI" "$_gpuless" "$_overlays"

	if [[ -z $_os ]]; then
		printf '[config]\nautoboot=1\nautoboot_list=1\nbootwait=3\nverification=1\nautohosoff=0\nautonogc=1\n' \
			>"$_stage/bootloader/hekate_ipl.ini"
		add_overlays "$_stage/switchroot/$DISTRO" "$_work" "${_extra_dtbos[@]}"
		((_kernel == 0)) || cp "$OUTPUT_DIR/uImage" "$_stage/switchroot/$DISTRO/uImage"
		return
	fi

	"$PROJECT_ROOT/build/install-sd.sh" -t "$_os" -e "$DISTRO-$_os" -f "$DISTRO" \
		-o "$OUTPUT_DIR" -s "$_stage" >/dev/null
	_entry=$_stage/bootloader/ini-tz/L4T-$DISTRO-$_os.ini
	write_entry "$(head -n 1 "$_entry")" "$(tail -n +2 "$_entry" | grep -v "^dtb_overlays=")" "$_entry" "$_gpuless" "$_overlays"
	add_overlays "$_stage/switchroot/$DISTRO-$_os" "$_work" "${_extra_dtbos[@]}"
	((_kernel == 0)) || cp "$OUTPUT_DIR/uImage" "$_stage/switchroot/$DISTRO-$_os/uImage"
	printf '[config]\nautoboot=1\nautoboot_list=0\nbootwait=0\nverification=1\nautohosoff=0\nautonogc=1\n\n[hekate-8m]\npayload=bootloader/payloads/hekate-8m.bin\n' \
		>"$_stage/bootloader/hekate_ipl.ini"
}

use_fbdev() {
	local -r _fs=$1 _work=$2
	local -r _schemas=/usr/share/glib-2.0/schemas
	local _path

	debugfs -R 'dump /etc/X11/xorg.conf '"$_work/xorg.conf.nvidia" "$_fs" 2>/dev/null
	cat >"$_work/xorg.conf" <<-EOF
		Section "Module"
		    Disable     "dri"
		EndSection

		Section "Device"
		    Identifier  "Tegra0"
		    Driver      "fbdev"
		    Option      "fbdev" "/dev/fb0"
		    Option      "Rotate" "CCW"
		EndSection
	EOF
	# Nix's compiler wrapper would add the dev shell's rpath.
	NIX_LDFLAGS='' "${CROSS_COMPILE}gcc" -O2 -shared -fPIC -nostdlib \
		-o "$_work/libxinitthreads.so" "$PROJECT_ROOT/emulator/xinitthreads.c"
	echo /usr/local/lib/libxinitthreads.so >"$_work/ld.so.preload"
	# Rotating in the driver turns off its RandR, so Xorg keeps the unrotated
	# size until told otherwise, and the session daemon would switch back to it.
	printf '[Seat:*]\ndisplay-setup-script=xrandr -s 1280x720\n' >"$_work/50-fbdev.conf"
	mkdir "$_work/schemas"
	debugfs -R "rdump $_schemas $_work/schemas" "$_fs" >/dev/null 2>&1
	printf '[com.canonical.unity.settings-daemon.plugins.xrandr]\nactive=false\n' \
		>"$_work/schemas/schemas/90_emulator.gschema.override"
	# The image's schemas use deprecated paths, and every one prints a warning.
	glib-compile-schemas "$_work/schemas/schemas" 2>/dev/null || die "cannot compile the image's GSettings schemas"

	printf 'rm /etc/X11/xorg.conf\nrm %s/gschemas.compiled\n' "$_schemas" >"$_work/fbdev-rm.cmd"
	cat >"$_work/fbdev-write.cmd" <<-EOF
		write $_work/xorg.conf.nvidia /etc/X11/xorg.conf.nvidia
		write $_work/xorg.conf /etc/X11/xorg.conf
		write $_work/libxinitthreads.so /usr/local/lib/libxinitthreads.so
		write $_work/ld.so.preload /etc/ld.so.preload
		write $_work/50-fbdev.conf /etc/lightdm/lightdm.conf.d/50-fbdev.conf
		write $_work/schemas/schemas/90_emulator.gschema.override $_schemas/90_emulator.gschema.override
		write $_work/schemas/schemas/gschemas.compiled $_schemas/gschemas.compiled
	EOF
	for _path in /etc/X11/xorg.conf.nvidia /etc/X11/xorg.conf /usr/local/lib/libxinitthreads.so \
		/etc/ld.so.preload /etc/lightdm/lightdm.conf.d/50-fbdev.conf \
		$_schemas/90_emulator.gschema.override $_schemas/gschemas.compiled; do
		printf 'sif %s mode 0100644\nsif %s uid 0\nsif %s gid 0\n' "$_path" "$_path" "$_path" >>"$_work/fbdev-write.cmd"
	done
	debugfs -w -f "$_work/fbdev-rm.cmd" "$_fs" >/dev/null 2>&1
	debugfs -w -f "$_work/fbdev-write.cmd" "$_fs" >/dev/null 2>&1
}


# nv-oem-config waits for a person to finish the setup wizard, so boot to the
# desktop instead and create the user on the first boot.
skip_setup() {
	local -r _fs=$1 _work=$2 _user=$3
	local -r _units=/etc/systemd/system

	cat >"$_work/emu-firstboot" <<-EOF
		#!/bin/sh
		set -e
		id -u $_user >/dev/null 2>&1 || useradd -m -s /bin/bash -G adm,sudo,audio,video,input,plugdev,render -c $_user $_user
		echo $_user:$_user | chpasswd
		touch /var/lib/emu-firstboot
	EOF
	cat >"$_work/emu-firstboot.service" <<-EOF
		[Unit]
		Description=Create the emulator user
		ConditionPathExists=!/var/lib/emu-firstboot
		Before=display-manager.service

		[Service]
		Type=oneshot
		ExecStart=/usr/local/sbin/emu-firstboot

		[Install]
		WantedBy=multi-user.target
	EOF
	printf '[Seat:*]\nautologin-user=%s\n' "$_user" >"$_work/60-emulator.conf"
	printf 'rm %s/default.target\n' "$_units" >"$_work/setup-rm.cmd"
	cat >"$_work/setup-write.cmd" <<-EOF
		write $_work/emu-firstboot /usr/local/sbin/emu-firstboot
		sif /usr/local/sbin/emu-firstboot mode 0100755
		write $_work/emu-firstboot.service $_units/emu-firstboot.service
		sif $_units/emu-firstboot.service mode 0100644
		symlink $_units/multi-user.target.wants/emu-firstboot.service $_units/emu-firstboot.service
		symlink $_units/default.target /usr/lib/systemd/system/graphical.target
		write $_work/60-emulator.conf /etc/lightdm/lightdm.conf.d/60-emulator.conf
		sif /etc/lightdm/lightdm.conf.d/60-emulator.conf mode 0100644
	EOF
	for _path in /usr/local/sbin/emu-firstboot $_units/emu-firstboot.service /etc/lightdm/lightdm.conf.d/60-emulator.conf; do
		printf 'sif %s uid 0\nsif %s gid 0\n' "$_path" "$_path" >>"$_work/setup-write.cmd"
	done
	debugfs -w -f "$_work/setup-rm.cmd" "$_fs" >/dev/null 2>&1
	debugfs -w -f "$_work/setup-write.cmd" "$_fs" >/dev/null 2>&1
}

# The archive has no ld.so.cache, so ldconfig.service would hold up sysinit on
# the first boot; nvfb-early.sh builds the cache on every boot anyway.
mask_ldconfig() {
	debugfs -w -R "symlink /etc/systemd/system/ldconfig.service /dev/null" "$1" >/dev/null 2>&1
}

# debugfs cannot remove a tree, so overwrite file by file; modules.dep then
# lists only the new modules. Removing and writing in one debugfs session
# hands the same block to two files.
install_modules() {
	local -r _fs=$1 _work=$2
	local _path

	mkdir "$_work/modules"
	tar -xzf "$OUTPUT_DIR/linux-modules.tar.gz" -C "$_work/modules"
	(
		cd "$_work/modules"
		find modules -type f -printf 'rm /usr/lib/%p\n' >"$_work/modules-rm.cmd"
		find modules -mindepth 1 -type d -printf 'mkdir /usr/lib/%p\n'
		find modules -type f | while read -r _path; do
			printf 'write %s /usr/lib/%s\n' "$_work/modules/$_path" "$_path"
		done
	) >"$_work/modules-write.cmd"
	debugfs -w -f "$_work/modules-rm.cmd" "$_fs" >/dev/null 2>&1
	debugfs -w -f "$_work/modules-write.cmd" "$_fs" >/dev/null 2>&1
}

main() {
	local _opt _hekate=$HEKATE_RELEASE_DIR _noble=$NOBLE_RELEASE_DIR _os='' _kernel=0 _gpuless=0 _image='' _user='' _work _root _root_start
	local -a _overlays=() _dtbos=()
	while getopts ':k:n:t:lgu:O:b:o:h' _opt; do
		case $_opt in
		k) _hekate=$(absolute_path "$OPTARG") ;;
		n) _noble=$(absolute_path "$OPTARG") ;;
		t) _os=$OPTARG ;;
		l) _kernel=1 ;;
		g) _gpuless=1 ;;
		u) _user=$OPTARG ;;
		O) _overlays+=("$OPTARG") ;;
		b) OUTPUT_DIR=$(absolute_path "$OPTARG") ;;
		o) _image=$(absolute_path "$OPTARG") ;;
		h)
			usage
			exit 0
			;;
		:) usage_error "option -$OPTARG needs an argument" ;;
		*) usage_error "unknown option -$OPTARG" ;;
		esac
	done
	shift $((OPTIND - 1))
	(($# == 0)) || usage_error "unexpected argument: $1"
	[[ -z $_os ]] || check_trusted_os "$_os"
	[[ -z $_user || $_user =~ ^[a-z][a-z0-9_-]*$ ]] || usage_error "bad user name: $_user"
	[[ $_os != optee ]] || _overlays=(optee "${_overlays[@]}")
	for _opt in "${_overlays[@]}"; do
		_dtbos+=("$OUTPUT_DIR/$_opt.dtbo")
	done
	[[ -d $_hekate/bootloader ]] || die "no bootloader/ in $_hekate (run emulator/fetch.sh)"
	[[ -d $_noble/switchroot/$DISTRO && -f $_noble/bootloader/ini/$INI ]] ||
		die "$_noble does not look like the switchroot Noble archive (run emulator/fetch.sh)"
	for _opt in "${_dtbos[@]}"; do
		[[ -f $_opt ]] || die "no overlay at $_opt"
	done
	if ((_kernel)); then
		[[ -f $OUTPUT_DIR/uImage && -f $OUTPUT_DIR/linux-modules.tar.gz ]] ||
			die "no kernel in $OUTPUT_DIR; run optee/linux/build.sh"
	fi
	[[ -n $_image ]] || _image=$OUTPUT_DIR/sd.img

	mkdir -p "$(dirname -- "$_image")"
	# The root file system is several GiB, too big for a tmpfs /tmp.
	_work=$(mktemp -d -p "$(dirname -- "$_image")")
	# shellcheck disable=SC2064
	trap "rm -rf '$_work'" EXIT
	mkdir "$_work/stage"
	stage "$_work/stage" "$_hekate" "$_noble" "$_os" "$_gpuless" "$_work" "$_kernel" "${_dtbos[@]}"

	truncate -s "${FAT_SIZE_MIB}M" "$_work/fat.img"
	# 4 KiB clusters keep the data area aligned; switchroot U-Boot fails on unaligned reads.
	mkfs.fat -F 32 -s 8 -n NXSD "$_work/fat.img" >/dev/null
	mcopy -s -i "$_work/fat.img" "$_work/stage/"* ::/

	# The archive's file system is nearly full, and debugfs corrupts it when it runs out.
	_root=$_work/root.img
	cat "$_noble"/switchroot/install/l4t.0* | dd of="$_root" bs=1M conv=sparse status=none
	e2fsck -fp "$_root" >/dev/null
	resize2fs "$_root" "$(($(stat -c %s "$_root") / 1048576 + ROOT_SLACK_MIB))M" >/dev/null 2>&1
	mask_ldconfig "$_root"
	((_gpuless == 0)) || use_fbdev "$_root" "$_work"
	((_kernel == 0)) || install_modules "$_root" "$_work"
	[[ -z $_user ]] || skip_setup "$_root" "$_work" "$_user"
	e2fsck -fn "$_root" >/dev/null 2>&1 || die "the root file system has errors after editing"

	_root_start=$(((FAT_START_MIB + FAT_SIZE_MIB) * 1024 * 1024))
	rm -f "$_image"
	truncate -s $((_root_start + $(stat -c %s "$_root"))) "$_image"
	printf 'label: dos\nstart=%dMiB, size=%dMiB, type=c\nstart=%d, type=83\n' \
		"$FAT_START_MIB" "$FAT_SIZE_MIB" $((_root_start / 512)) | sfdisk -q "$_image"
	dd if="$_work/fat.img" of="$_image" bs=1M seek="$FAT_START_MIB" conv=notrunc status=none
	dd if="$_root" of="$_image" bs=1M seek=$((FAT_START_MIB + FAT_SIZE_MIB)) conv=notrunc,sparse status=none
	echo "$_image"
}

main "$@"
