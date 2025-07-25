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

#include <llvm/Support/FormatVariadic.h>

#include "syntax/syntax.h"

namespace serene {

llvm::StringRef print(Syntax const &s) {
  std::string result;
  llvm::TypeSwitch<const Syntax *>(&s)
      .Case<AtomSyntax>(
          [](auto *A) { result = llvm::formatv("Atom({0})", A->getData()); })
      .Case<ListSyntax>([](auto *L) {
        std::string es;

        llvm::for_each(L->elements(), [&](const std::unique_ptr<Syntax> &e) {
          es.append(" " + serene::print(*e).str());
        });

        return llvm::formatv("List({0})", es);
      })
      .Case<VectorSyntax>([](auto *V) {
        std::string es;

        llvm::for_each(V->elements(), [&](const std::unique_ptr<Syntax> &e) {
          es.append(" " + serene::print(*e).str());
        });

        return llvm::formatv("Vec({0})", es);
      })
      .Case<QuoteSyntax>([](auto *Q) {
        return llvm::formatv("Quote({0})", print(Q->getQuoted()));
      })
      .Case<QuasiQuoteSyntax>([](auto *Q) {
        return llvm::formatv("QuasQuote({0})", print(Q->getQuasiQuoted()));
      })
      .Case<StringSyntax>(
          [](auto *S) { return llvm::formatv("String({0})", S->getText()); });

  llvm_unreachable("unknown syntax kind");
}

} // namespace serene
