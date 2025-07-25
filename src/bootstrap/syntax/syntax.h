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

#include <llvm/ADT/SmallVector.h>
#include <llvm/ADT/StringExtras.h>
#include <llvm/ADT/StringRef.h>
#include <llvm/Support/Error.h>
#include <llvm/Support/ErrorHandling.h>
#include <llvm/Support/raw_ostream.h>
#include "llvm/ADT/TypeSwitch.h"
#include "llvm/Support/Casting.h"
#include <cstdint>
#include <memory>

#include "config.h"
#include "metadata.h"
#include "concepts.h"

namespace serene {

// tag for each node kind
enum class SyntaxKind : std::uint8_t {
  Atom,
  List,
  Quote,
  QuasiQuote,
  Vector,
  String
};

class Syntax {

protected:
  Metadata metadata;
  SyntaxKind kind;
  Syntax(Metadata m, SyntaxKind k) : metadata(m), kind(k) {}
  Syntax(Syntax &other)                      = default;
  Syntax(Syntax &&other)                     = default;
  Syntax &operator=(Syntax &&other) noexcept = default;
  Syntax &operator=(const Syntax &other)     = default;

public:
  [[nodiscard]] SyntaxKind getKind() const { return kind; }
  [[nodiscard]] const Metadata &getMetadata() const { return metadata; }
  virtual ~Syntax() = default;
};

// one subclass per constructor
class AtomSyntax : public Syntax {
  llvm::StringRef data;

public:
  AtomSyntax(Metadata m, llvm::StringRef data)
      : Syntax(m, SyntaxKind::Atom), data(data) {}
  [[nodiscard]] llvm::StringRef getData() const { return data; }
  static bool classof(const Syntax *S) {
    return S->getKind() == SyntaxKind::Atom;
  }
};

class StringSyntax : public Syntax {
  llvm::StringRef text;

public:
  StringSyntax(Metadata m, llvm::StringRef t)
      : Syntax(m, SyntaxKind::String), text(t) {}

  [[nodiscard]] llvm::StringRef getText() const { return text; }

  static bool classof(const Syntax *S) {
    return S->getKind() == SyntaxKind::String;
  }
};

class ListSyntax : public Syntax {
  llvm::SmallVector<std::unique_ptr<Syntax>, 4> elems;

public:
  ListSyntax(Metadata m, llvm::SmallVector<std::unique_ptr<Syntax>, 4> es)
      : Syntax(m, SyntaxKind::List), elems(std::move(es)) {}
  [[nodiscard]] const llvm::SmallVector<std::unique_ptr<Syntax>, 4> &
  elements() const {
    return elems;
  }
  static bool classof(const Syntax *S) {
    return S->getKind() == SyntaxKind::List;
  }
};

class VectorSyntax : public Syntax {
  llvm::SmallVector<std::unique_ptr<Syntax>, 4> elems;

public:
  VectorSyntax(Metadata m, llvm::SmallVector<std::unique_ptr<Syntax>, 4> es)
      : Syntax(m, SyntaxKind::Vector), elems(std::move(es)) {}

  [[nodiscard]] const llvm::SmallVector<std::unique_ptr<Syntax>, 4> &
  elements() const {
    return elems;
  }

  static bool classof(const Syntax *S) {
    return S->getKind() == SyntaxKind::Vector;
  }
};

class QuoteSyntax : public Syntax {
  std::unique_ptr<Syntax> quoted;

public:
  QuoteSyntax(Metadata m, std::unique_ptr<Syntax> q)
      : Syntax(m, SyntaxKind::Quote), quoted(std::move(q)) {}

  [[nodiscard]] const Syntax &getQuoted() const { return *quoted; }

  static bool classof(const Syntax *S) {
    return S->getKind() == SyntaxKind::Quote;
  }
};

class QuasiQuoteSyntax : public Syntax {
  std::unique_ptr<Syntax> qquoted;

public:
  QuasiQuoteSyntax(Metadata m, std::unique_ptr<Syntax> q)
      : Syntax(m, SyntaxKind::QuasiQuote), qquoted(std::move(q)) {}

  [[nodiscard]] const Syntax &getQuasiQuoted() const { return *qquoted; }

  static bool classof(const Syntax *S) {
    return S->getKind() == SyntaxKind::QuasiQuote;
  }
};

llvm::StringRef print(Syntax const &s);
/*
// pattern‑matching with TypeSwitch
void printSyntax(const Syntax *S) {
  llvm::TypeSwitch<const Syntax *>(S)
      .Case<AtomSyntax>(
          [](auto *A) { llvm::outs() << "Atom(" << A->getText() << ")\n"; })
      .Case<ListSyntax>([](auto *L) {
        llvm::outs() << "List of " << L->elements().size() << " elems\n";
      })
      // … other cases …
      .Default([](auto *) { llvm_unreachable("unknown syntax kind"); });
}
*/
} // namespace serene
