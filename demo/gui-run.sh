#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Run the isolation demo in a terminal.

set -eEuo pipefail

main() {
	local -r _user_id=$(id -u)
	local _demo_script
	_demo_script=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/tz-isolation-demo.sh

	export DISPLAY=:0
	export XDG_RUNTIME_DIR=/run/user/$_user_id
	export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$_user_id/bus

	# shellcheck disable=SC2016
	setsid gnome-terminal --maximize --hide-menubar --zoom=0.6 -- \
		bash -c 'sudo bash "$1"; read -r -n1 -s' _ "$_demo_script" \
		>/dev/null &
}

main "$@"
