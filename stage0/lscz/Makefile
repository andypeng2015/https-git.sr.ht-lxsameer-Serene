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

# The wasi interpreter that should be built separately
WASI ?= iwasm

VERSION   ?= 0.0.0.
SANITIZER ?= 1
DEFAULT_LOG_LEVEL ?= LOG_LEVEL_TRACE

EXTRA_CFLAGS  ?=
EXTRA_LDFLAGS ?=

LSCZ_DIR        := $(dir $(lastword $(MAKEFILE_LIST)))

SYSROOT        ?= $(CURDIR)/sysroot
LSCZ_BUILD_DIR ?= $(BUILD_DIR)
LSCZ_NATIVE_BUILD_DIR ?= $(BUILD_DIR)/native/


# Auto discover any C file except for tests and temporary files
SRCS := $(shell find $(LSCZ_DIR) -type f -name '*.c' \
	  ! -iname '.#*' \
	  ! -iname '#*' \
          ! -path '*/tests/*')

# Make list of object files out of sources by rewriting their name and path
OBJS := $(SRCS:%.c=$(LSCZ_BUILD_DIR)/%.o)
OBJS_NATIVE :=  $(SRCS:%.c=$(LSCZ_NATIVE_BUILD_DIR)/%.o)

TESTS_DIR := $(LSCZ_DIR)/tests/
TESTS := $(shell find $(TESTS_DIR) -type f -name '*.c' \
	  ! -iname '.#*' \
	  ! -iname '#*' )

# We don't want to link main.o to the tests binary since criterion comes with a useful
# default main implementation
OBJS_NO_MAIN_NATIVE := $(filter-out $(LSCZ_NATIVE_BUILD_DIR)/stage0/lscz/main.o,$(OBJS_NATIVE))
TESTS_OBJS_NATIVE := $(OBJS_NO_MAIN_NATIVE) $(TESTS:%.c=$(LSCZ_NATIVE_BUILD_DIR)/%.o)
# --------------------------------------------------
# Flags
# --------------------------------------------------
COMMON_CFLAGS := -std=c23 -Wall -Wextra -Wpedantic -Werror -O2 \
		-D _FILE_OFFSET_BITS=64 \
		-DDEFAULT_LOG_LEVEL=$(DEFAULT_LOG_LEVEL) \
		-I$(LSCZ_DIR)

WASI_CFLAGS := \
	--target=wasm32-wasi \
	--sysroot=$(SYSROOT) \
	$(COMMON_CFLAGS) \
	-fno-stack-protector -fno-exceptions -fno-rtti \
	-fno-unwind-tables -fno-asynchronous-unwind-tables \
	-DTARGET_WASI \
	$(EXTRA_CFLAGS)

WASI_LDFLAGS := \
	--target=wasm32-wasi \
	--sysroot=$(SYSROOT) \
	$(COMMON_CFLAGS) \
	-Oz -fuse-ld=lld \
	-Wl,--gc-sections -Wl,--no-entry \
	$(EXTRA_LDFLAGS)

NATIVE_CFLAGS := $(COMMON_CFLAGS) $(EXTRA_CFLAGS)

NATIVE_LDFLAGS := \
	-Oz \
	$(EXTRA_LDFLAGS)


NATIVE_TEST_LDFLAGS = -Wl,--no-gc-sections # Otherwise, tests we get removed

DEPFLAGS = -MMD -MP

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

TEST_TARGET_WASI   := tests.wasm
TEST_TARGET_NATIVE := tests

# --- WASI build ---
stage0: setup $(TARGET_WASI)

$(TARGET_WASI): $(OBJS)
	$(call linking,"WASI",$<)
	@mkdir -p $(dir $@)
	$(CC) $(WASI_LDFLAGS) -o $(LSCZ_BUILD_DIR)/$@ $^
	@echo ""

$(LSCZ_BUILD_DIR)/%.o: %.c
	$(call compiling,"WASI",$<)
	@mkdir -p $(dir $@)
	$(CC) $(WASI_CFLAGS) $(DEPFLAGS) -c $< -o $@
	@echo ""

# --- Native build ---
stage0-native: setup $(TARGET_NATIVE)

$(TARGET_NATIVE): $(OBJS_NATIVE)
	$(call linking,"Native",$<)
	@mkdir -p $(dir $@)
	$(CC) $(NATIVE_LDFLAGS) -o $(LSCZ_BUILD_DIR)/$@ $^
	@echo ""

$(LSCZ_NATIVE_BUILD_DIR)/%.o: %.c
	$(call compiling,"Native",$<)
	@mkdir -p $(dir $@)
	$(CC) $(NATIVE_CFLAGS) $(DEPFLAGS) -c $< -o $@ -I$(LSCZ_DIR)
	@echo ""

## --- Tests ---
stage0-run-tests-native: stage0-tests-native
	@echo -e "\n--- Native Stage0 Tests ---"
	$(LSCZ_NATIVE_BUILD_DIR)/tests/$(TEST_TARGET_NATIVE)


stage0-tests-native: setup $(TEST_TARGET_NATIVE)

$(TEST_TARGET_NATIVE): $(TESTS_OBJS_NATIVE)
	$(call linking,"Native",$<)
	@mkdir -p $(dir $@)
	$(CC) $(NATIVE_LDFLAGS) $(NATIVE_TEST_LDFLAGS) -o \
		$(LSCZ_NATIVE_BUILD_DIR)/tests/$@ $(shell pkg-config criterion --libs) $^


$(LSCZ_NATIVE_BUILD_DIR)/%.o: %.c
	$(call compiling,"Native",$<)
	@mkdir -p $(dir $@)
	$(CC) $(NATIVE_CFLAGS) $(DEPFLAGS) -c $< -o $@ -I$(LSCZ_DIR) $(shell pkg-config criterion --cflags)

-include $(OBJS:.o=.d) $(OBJS_NATIVE:.o=.d)

# --- Utility ---
setup:
	mkdir -p $(LSCZ_BUILD_DIR)/tests
	mkdir -p $(LSCZ_BUILD_DIR)/native/tests

clean-stage0:
	rm -rf $(LSCZ_BUILD_DIR)

.PHONY: stage0 stage0-native clean-stage0 stage0-tests stage0-tests-native stage0-run-tests-native stage0-run-tests
