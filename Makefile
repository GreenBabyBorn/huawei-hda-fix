# Standalone wrapper: real kbuild rules live in Kbuild (kbuild prefers
# Kbuild over Makefile for external modules, so both files can coexist).
KDIR ?= /lib/modules/$(shell uname -r)/build

.PHONY: all clean

all:
	$(MAKE) -C $(KDIR) M=$(CURDIR) modules

clean:
	$(MAKE) -C $(KDIR) M=$(CURDIR) clean
