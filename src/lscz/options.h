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

#pragma once
#include <llvm/TargetParser/Triple.h> // for Triple

#include <cstdint>

namespace serene {
/// This enum describes the different optimization level of the compiler
/// in order. Anything below `O0` is considered only for debugging
enum class OptimizationLevel : std::uint8_t {
  O0,
  O1,
  O2,
  O3,
};

/// Options describes the compiler options that can be passed to the
/// compiler via command line. Anything that user should be able to
/// tweak about the compiler has to end up here regardless of the
/// different subsystem that might use it.
struct Options {

  bool verbose = false;

  /// Whether to use colors for the output or not
  bool withColors = true;

  // JIT related flags
  bool JITenableObjectCache              = true;
  bool JITenableGDBNotificationListener  = true;
  bool JITenablePerfNotificationListener = true;
  bool JITLazy                           = false;

  // We will use this triple to generate code that will endup in the binary
  // for the target platform. If we're not cross compiling, `targetTriple`
  // will be the same as `hostTriple`.
  llvm::Triple targetTriple;

  // This triple will be used in code generation for the host platform in
  // complie time. For example any function that will be called during
  // the compile time has to run on the host. So we need to generate
  // appropriate code for the host. If the same function has to be part
  // of the runtime, then we use `targetTriple` again to generate the code
  // for the target platform. So, we might end up with two version of the
  // same function.
  llvm::Triple hostTriple;

  OptimizationLevel optimizationLevel = OptimizationLevel::O0;
};

} // namespace serene
