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

VERSION   ?= 0.0.0.
SANITIZER ?= 1

EXTRA_CFLAGS  ?=
EXTRA_LDFLAGS ?=

SYSROOT        ?= $(CURDIR)/sysroot
LSCZ_BUILD_DIR ?= $(BUILD_DIR)/stage0/lscz
LSCZ_DIR        := $(dir $(lastword $(MAKEFILE_LIST)))

# Sources and objects
SRCS  := $(LSCZ_DIR)/main.c \
         $(LSCZ_DIR)/readline.c \
	 $(LSCZ_DIR)/reader.c

OBJS  := $(patsubst $(LSCZ_DIR)/%.c,$(LSCZ_BUILD_DIR)/%.o,$(SRCS))
OBJS_NATIVE := $(patsubst $(LSCZ_DIR)/%.c,$(LSCZ_BUILD_DIR)/native_%.o,$(SRCS))

# --------------------------------------------------
# Flags
# --------------------------------------------------
COMMON_CFLAGS := -std=c23 -Wall -Wextra -Wpedantic -Werror -O2 \
		-D _FILE_OFFSET_BITS=64 \
		-I$(LSCZ_DIR)

WASI_CFLAGS := \
	--target=wasm32-wasi \
	--sysroot=$(SYSROOT) \
	$(COMMON_CFLAGS) \
	-fno-stack-protector -fno-exceptions -fno-rtti \
	-fno-unwind-tables -fno-asynchronous-unwind-tables \
	$(EXTRA_CFLAGS)

WASI_LDFLAGS := \
	--target=wasm32-wasi \
	--sysroot=$(SYSROOT) \
	$(COMMON_CFLAGS) \
	-Oz -fuse-ld=lld \
	-Wl,--gc-sections -Wl,--no-entry \
	$(EXTRA_LDFLAGS)

NATIVE_CFLAGS := \
	-std=c23 -Wall -Wextra -Wpedantic -Werror -O2 \
	-D _FILE_OFFSET_BITS=64 \
	$(EXTRA_CFLAGS)

NATIVE_LDFLAGS := \
	-Oz -fuse-ld=lld \
	$(EXTRA_LDFLAGS)

# Sanitizers only make sense on native builds
ifeq ($(SANITIZER),1)
  NATIVE_CFLAGS  += -fsanitize=address,undefined -fno-omit-frame-pointer -g
  NATIVE_LDFLAGS += -fsanitize=address,undefined
endif

# --------------------------------------------------
# Targets
# --------------------------------------------------
TARGET_WASI   := lscz.wasm
TARGET_NATIVE := lscz


# --- WASI build ---
stage0: setup $(TARGET_WASI)

$(TARGET_WASI): $(OBJS)
	@echo "--- Linking WASI Stage0 $^ ---"
	$(CC) $(WASI_LDFLAGS) -o $(LSCZ_BUILD_DIR)/$@ $^
	@echo ""

$(LSCZ_BUILD_DIR)/%.o: $(LSCZ_DIR)/%.c
	@echo "--- Compiling WASI Stage0 $< ---"
	$(CC) $(WASI_CFLAGS) -c $< -o $@
	@echo ""

# --- Native build ---
stage0-native: setup $(TARGET_NATIVE)

$(TARGET_NATIVE): $(OBJS_NATIVE)
	@echo "--- Linking Native $^ ---"
	$(CC) $(NATIVE_LDFLAGS) -o $(LSCZ_BUILD_DIR)/$@ $^
	@echo ""

$(LSCZ_BUILD_DIR)/native_%.o: $(LSCZ_DIR)/%.c
	@echo "--- Compiling Native Stage0 $< ---"
	$(CC) $(NATIVE_CFLAGS) -c $< -o $@
	@echo ""

# --- Utility ---
setup:
	mkdir -p $(LSCZ_BUILD_DIR)

clean-stage0:
	rm -rf $(LSCZ_BUILD_DIR)

.PHONY: stage0 stage0-native clean-stage0 all
