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


BOLD=\033[1m
COLOUR_GREEN=\033[0;32m
COLOUR_RED=\033[0;31m
COLOUR_YELLOW=\033[1;33m
COLOUR_END=\033[0m

define compiling
	@echo -e "\n--> $(COLOUR_GREEN)Compiling$(COLOUR_END) $(COLOUR_BULE)$(1)$(COLOUR_END): $(BOLD)$(realpath $(2))$(COLOUR_END)\n"
endef

define linking
	@echo -e "\n--> $(COLOUR_YELLOW)Linking$(COLOUR_END) $(1): $(BOLD)$(realpath $(2))$(COLOUR_END)\n"
endef

BUILD_DIR ?= $(CURDIR)/build/

include stage0/lscz/Makefile

all: stage0 stage0-native test-all

clean: clean-stage0
	find $(CURDIR) -iname "*~" -delete
	rm -rf $(BUILD_DIR)

test-all:  stage0-run-tests-native

default: stage0

.PHONY: all clean test-all
