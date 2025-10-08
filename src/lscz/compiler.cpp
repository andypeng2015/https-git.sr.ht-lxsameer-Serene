/* -*- C++ -*-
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

#include <llvm/Support/FormatAdapters.h>
#include <llvm/Support/TargetSelect.h>

#include "jit.h"
#include "utils.h"

namespace serene {
Compiler::Compiler(std::unique_ptr<Options> options)
    : options(std::move(options)) {

  llvm::InitializeNativeTarget();
  llvm::InitializeNativeTargetAsmPrinter();

  auto engine = jit::makeJIT(*this->options);
  if (!engine) {
    panic(llvm::formatv(
              "Can't initialize the just in time compiler\n  Error: '{0}'",
              llvm::fmt_consume(engine.takeError()))
              .str());
  }
  this->engine = std::move(*engine);
}

}; // namespace serene
