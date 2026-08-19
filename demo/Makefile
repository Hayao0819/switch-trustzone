# SPDX-License-Identifier: MIT
# The distro linux-headers ship x86 host binaries, so KDIR needs a native tree.
obj-m := tzdemo.o smcprobe.o
KDIR ?= $(HOME)/kbuild

all: modules tzmem

modules:
	$(MAKE) -C $(KDIR) M=$(CURDIR) modules

tzmem: tzmem.c
	$(CC) -O2 -Wall -o $@ $<

clean:
	$(MAKE) -C $(KDIR) M=$(CURDIR) clean
	rm -f tzmem

.PHONY: all modules clean
