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

#include <llvm/ADT/StringExtras.h>
#include <llvm/ADT/StringRef.h>
#include <llvm/Support/raw_ostream.h>

namespace serene {

class Metadata {
public:
  int line   = 0;
  int column = 0;
  llvm::StringRef filename;

  Metadata() = default;
  Metadata(int line, int col, llvm::StringRef filename = "")
      : line(line), column(col), filename(filename) {}

  void print(llvm::raw_ostream &OS) const {
    OS << filename << ":" << line << ":" << column;
  }

  [[nodiscard]] std::string toString() const {
    return (llvm::Twine(filename) + ":" + llvm::Twine(line) + ":" +
            llvm::Twine(column))
        .str();
  }
};

} // namespace serene
