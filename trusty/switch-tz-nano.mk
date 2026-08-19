# SPDX-License-Identifier: MIT
# ?= variables must precede the include, := variables must follow it.

SMP_MAX_CPUS := 4
SYMTAB_ENABLED := false

include project/generic-arm-tz-inc.mk

TRUSTY_BUILTIN_USER_TASKS :=
TRUSTY_ALL_USER_TASKS :=
