# Serene programming language
# Copyright (C) 2019-2025 Sameer Rahmani <lxsameer@lxsameer.com>
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.

# This Makefile is just to build the bootstrap and it will eventually
# goes away


# These variables are specifically meant to be overridable via the make
# command-line.
# ?= doesn't work for CC and AR because make has a default value for them.
ifeq ($(origin CC), default)
# I personally use `zig cc` which makes it easier to cross compile. No need
# to build a toolchain for it.
CC := clang
endif
NM ?= $(patsubst %clang,%llvm-nm,$(filter-out ccache sccache,$(CC)))
ifeq ($(origin AR), default)
AR = $(patsubst %clang,%llvm-ar,$(filter-out ccache sccache,$(CC)))
endif

VERSION ?= 0.0.0.
EXTRA_CFLAGS ?= -DNDEBUG
# The directory should contain wasi-libc's sysroot
SYSROOT ?= $(CURDIR)/sysroot

LSCZ_BUILD_DIR ?= $(BUILD_DIR)/stage0/lscz

LSCZ_DIR := $(dir $(lastword $(MAKEFILE_LIST)))

# Sources and objects
SRCS := $(LSCZ_DIR)/main.c
OBJS := $(patsubst $(LSCZ_DIR)/%.c,$(LSCZ_BUILD_DIR)/%.o,$(SRCS))

CFLAGS := \
	--target=wasm32-wasi \
	--sysroot=$(SYSROOT) \
	-std=c11 \
	-Wall -Wextra -Wpedantic -Werror -O2 \
	-D _FILE_OFFSET_BITS=64 \
	-fno-stack-protector \
	-fno-exceptions \
	-fno-rtti \
	-fno-unwind-tables \
	-fno-asynchronous-unwind-tables \
	$(EXTRA_CFLAGS)

LDFLAGS := \
	-target wasm32-wasi \
	--sysroot=$(SYSROOT) \
	-Oz \
	-fuse-ld=lld \
	-Wl,--gc-sections \
	-Wl,--no-entry \
	--rtlib=compiler-rt


TARGET := lscz.wasm

# ---- Rules ----
stage0: setup $(TARGET)

$(TARGET): $(OBJS)
	@echo "--- Linking Stage0 ---"
	$(LD) $(LDFLAGS) -o $(LSCZ_BUILD_DIR)/$@ $^
	@echo ""

$(LSCZ_BUILD_DIR)/%.o: $(LSCZ_DIR)/%.c
	@echo "--- Compiling Stage0 ---"
	$(CC) $(CFLAGS) -c $< -o $@
	@echo ""

setup:
	mkdir -p $(LSCZ_BUILD_DIR)
clean-stage0:
	rm -rf $(LSCZ_BUILD_DIR)


.PHONY: stage0 stage0-clean
