/*
 * Serene programming language
 * Copyright (C) 2019-2025 Sameer Rahmani <lxsameer@lxsameer.com>
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 */

#include "compiler.h"
#include "utils.h"

#include <memory>

auto main(int argc, const char *argv[]) -> int {
  UNUSED(argc);
  UNUSED(argv);
  try {
    auto opt = std::make_unique<serene::Options>();

    llvm::Triple machine("x86_64-unknown-linux");
    opt->hostTriple   = machine;
    opt->targetTriple = machine;

    auto compiler = std::make_unique<serene::Compiler>(std::move(opt));

  } catch (const std::exception &) {
    // We use cpp exception only for panics so any exception would be a panic
    return EXIT_FAILURE;
  }
  return 0;
}
