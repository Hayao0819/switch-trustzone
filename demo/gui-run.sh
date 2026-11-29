#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Run the isolation demo in a terminal.

set -eEuo pipefail

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-- DEMO-OPTION...]
		Open a maximized GNOME Terminal on display :0 running tz-isolation-demo.sh
		under sudo. Options after -- go to the demo.

		  -h  show this help
	EOF
}

main() {
	local -r _user_id=$(id -u)
	local _opt _demo_script
	while getopts ':h' _opt; do
		case $_opt in
		h)
			usage
			exit 0
			;;
		*)
			echo "error: unknown option -$OPTARG" >&2
			echo "Try '${0##*/} -h' for help." >&2
			exit 2
			;;
		esac
	done
	shift $((OPTIND - 1))
	_demo_script=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/tz-isolation-demo.sh

	export DISPLAY=:0
	export XDG_RUNTIME_DIR=/run/user/$_user_id
	export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$_user_id/bus

	# shellcheck disable=SC2016
	setsid gnome-terminal --maximize --hide-menubar --zoom=0.6 -- \
		bash -c 'sudo bash "$@"; read -r -n1 -s' _ "$_demo_script" "$@" \
		>/dev/null &
}

main "$@"
