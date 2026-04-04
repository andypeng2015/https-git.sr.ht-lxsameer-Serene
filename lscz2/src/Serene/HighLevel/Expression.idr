{- Serene programming language
Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>

This program is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.

This program is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
GNU General Public License for more details.

You should have received a copy of the GNU General Public License
along with this program.  If not, see <https://www.gnu.org/licenses/>.
-}
module Serene.HighLevel.Expression

import Data.List
import Data.String

import Serene.Core

-------------------------------------------------------------------------------
-- Symbols
-------------------------------------------------------------------------------
public export
record Symbol where
  constructor MkSymbol
  name : Name

-------------------------------------------------------------------------------
-- Expressions
-------------------------------------------------------------------------------

||| Surface-level expression type.
|||
||| Extended for dependent types: includes Pi, Arrow (non-dependent function
||| sugar), Let, Type (universe), and Hole (for future unification).
public export
data Expr
  = Sym   Metadata Symbol
  | Lam   Metadata Expr Expr
  | App   Metadata Expr Expr
  | Ann   Metadata Expr Expr -- TODO: Quantity
  | Lit   Metadata Integer


public export
HasMetadata Expr where
  metadata (Sym m _)           = m
  metadata (Lam m _ _)     = m
  metadata (App m _ _)         = m
  metadata (Ann m _ _)         = m
  metadata (Lit m _)           = m


public export
Show Expr where
  show (Sym _ n)          = n.name
  show (Lam _ param body) = "(fn \{show param} \{show body})"
  show (App m f x)        = "(\{show f} \{show x})"
  show (Ann _ e ty)       = "(: \{show e} \{show ty})"
  show (Lit _ n)          = show n
