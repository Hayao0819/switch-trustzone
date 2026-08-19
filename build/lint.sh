#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Run repository linters.
# Usage: lint.sh [--no-git]     (--no-git skips checks that need a work tree)

set -eEuo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
RUN_GIT_CHECKS=1
[[ ${1:-} == --no-git ]] && RUN_GIT_CHECKS=0
LINT_FAILED=0
run_check() {
	local -r _label=$1
	echo "== $_label"
	shift
	"$@" || LINT_FAILED=1
}

mapfile -t SHELL_FILES < <(find build demo hekate tf-a trusty \
	-path 'hekate/upstream' -prune -o \
	-path 'tf-a/fork' -prune -o \
	-path 'tf-a/upstream' -prune -o \
	-name '*.sh' -type f -print | sort)
mapfile -t C_SOURCE_FILES < <(printf '%s\n' demo/*.c)
mapfile -t MARKDOWN_FILES < <(find . -name '*.md' -not -path './*/upstream/*' -not -path './*/fork/*' -not -path './.git/*' | sort)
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
	echo "== flake input vs submodule pin"
	TFA_SUBMODULE_PIN=$(git ls-files -s tf-a/fork | awk '{print $2}')
	TFA_FLAKE_PIN=$(python3 -c 'import json;print(json.load(open("flake.lock"))["nodes"]["tf-a-src"]["locked"]["rev"])')
	if [[ -n $TFA_FLAKE_PIN && $TFA_SUBMODULE_PIN != "$TFA_FLAKE_PIN" ]]; then
		echo "  tf-a/fork is $TFA_SUBMODULE_PIN but flake.lock has $TFA_FLAKE_PIN" >&2
		LINT_FAILED=1
	else
		echo "  ${TFA_SUBMODULE_PIN:-unknown}"
	fi
fi

if ((LINT_FAILED)); then
	echo "lint failed" >&2
	exit 1
fi
echo "all clean"
