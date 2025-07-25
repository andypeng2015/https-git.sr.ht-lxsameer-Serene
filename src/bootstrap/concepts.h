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

#include <llvm/ADT/StringRef.h>
#include <concepts>
#include "utils.h"

namespace serene {

template <typename T>
concept Printable = requires(T const &t) {
  { printIml(t) } -> std::same_as<llvm::StringRef>;
};

inline constexpr struct print_fn {
  // Fallback to an error
  template <typename T>
  auto operator()(T const &t) const {
    UNUSED(t);
    static_assert(Printable<T>, "Type does not satisfy Printable<T>");
  }

  // constrained overload: actually calls the ADL-found eval()
  template <Printable T>
  auto operator()(T const &t) const {
    return printImpl(t);
  }
} printCPO{};

template <Printable T>
llvm::StringRef print(T const &t) {
  return printImpl(t);
}

} // namespace serene
