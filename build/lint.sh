#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Run repository linters.

set -eEuo pipefail

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-n]
		Run the shell, C, Nix, Markdown and EditorConfig linters.

		  -n  skip the checks that need a git work tree
		  -h  show this help
	EOF
}

RUN_GIT_CHECKS=1
while getopts ':nh' OPT; do
	case $OPT in
	n) RUN_GIT_CHECKS=0 ;;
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
if (($#)); then
	echo "error: unexpected argument: $1" >&2
	exit 2
fi

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
LINT_FAILED=0
run_check() {
	local -r _label=$1
	echo "== $_label"
	shift
	"$@" || LINT_FAILED=1
}

check_flake_pin() {
	local -r _submodule=$1 _input=$2
	local _submodule_pin _flake_pin
	_submodule_pin=$(git ls-files -s "$_submodule" | awk '{print $2}')
	_flake_pin=$(python3 -c 'import json, sys; print(json.load(open("flake.lock"))["nodes"][sys.argv[1]]["locked"]["rev"])' "$_input")
	if [[ $_submodule_pin != "$_flake_pin" ]]; then
		echo "  $_submodule is $_submodule_pin but flake.lock has $_flake_pin for $_input" >&2
		LINT_FAILED=1
	else
		echo "  $_submodule $_submodule_pin"
	fi
}

mapfile -t SHELL_FILES < <(find build demo emulator hekate optee tf-a trusty \
	-path 'hekate/upstream' -prune -o \
	-path 'optee/upstream' -prune -o \
	-path 'optee/out' -prune -o \
	-path 'optee/linux/kernel-4.9' -prune -o \
	-path 'optee/linux/nvidia' -prune -o \
	-path 'optee/linux/nvgpu' -prune -o \
	-path 'optee/linux/out' -prune -o \
	-path 'emulator/upstream' -prune -o \
	-path 'emulator/fork' -prune -o \
	-path 'emulator/build' -prune -o \
	-path 'tf-a/fork' -prune -o \
	-path 'tf-a/upstream' -prune -o \
	-name '*.sh' -type f -print | sort)
mapfile -t C_SOURCE_FILES < <(printf '%s\n' demo/*.c)
mapfile -t MARKDOWN_FILES < <(find . -name '*.md' -not -path './*/upstream/*' -not -path './*/fork/*' -not -path './*/build/*' -not -path './optee/linux/*/*' -not -path './.git/*' | sort)
mapfile -t NIX_FILES < <(find . -name '*.nix' -not -path './.git/*' | sort)

run_check shellcheck shellcheck -x "${SHELL_FILES[@]}"

# cppcheck cannot see kernel headers, so it only judges what is in these files.
run_check cppcheck cppcheck --quiet --error-exitcode=1 --enable=warning,style,performance \
	--suppress=missingIncludeSystem --suppress=unusedFunction \
	--inline-suppr "${C_SOURCE_FILES[@]}"

run_check statix statix check .
run_check deadnix deadnix --fail "${NIX_FILES[@]}"

run_check markdownlint markdownlint "${MARKDOWN_FILES[@]}"
run_check editorconfig editorconfig-checker

if ((RUN_GIT_CHECKS)); then
	echo "== flake inputs vs submodule pins"
	check_flake_pin tf-a/fork tf-a-src
	check_flake_pin optee/upstream optee-src
	check_flake_pin hekate/upstream hekate-src
fi

if ((LINT_FAILED)); then
	echo "lint failed" >&2
	exit 1
fi
echo "all clean"
