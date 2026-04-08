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
import Data.Nat
import Data.String

import Serene.Core

-------------------------------------------------------------------------------
-- Quantity
-------------------------------------------------------------------------------
public export
data Quantity = Zero | One | Many

public export
Show Quantity where
  show Zero = "0"
  show One  = "1"
  show Many = "ω"

public export
Eq Quantity where
  Zero == Zero = True
  One  == One  = True
  Many == Many = True
  _    == _    = False

-------------------------------------------------------------------------------
-- Literal
-------------------------------------------------------------------------------
public export
data Literal
  = LitInt Integer
  | LitStr String
  | LitFloat Double

public export
Show Literal where
  show (LitInt n)   = show n
  show (LitStr s)   = show s
  show (LitFloat d) = show d

-------------------------------------------------------------------------------
-- Level
-------------------------------------------------------------------------------
public export
Level : Type
Level = Nat

-------------------------------------------------------------------------------
-- Expressions
-------------------------------------------------------------------------------

mutual
  ||| A symbol: name with optional type annotation and quantity.
  |||
  ||| `(: x Nat)` produces `MkSymbol "x" (Just Nat) Many`.
  ||| `(: x Nat 1)` produces `MkSymbol "x" (Just Nat) One` (binding sites only).
  ||| Bare `x` produces `MkSymbol "x" Nothing Many`.
  |||
  ||| At binding sites, the type declares what the binding has.
  ||| At use sites, the type adds a unification constraint (quantity must be omitted).
  public export
  data Symbol = MkSymbol Name (Maybe Expr) Quantity

  ||| A pattern for binding sites.
  public export
  data Pattern
    = PVar  Metadata Symbol                -- variable: x or (: x Nat)
    | PCon  Metadata Name (List Pattern)   -- constructor: (cons x xs)
    | PWild Metadata                       -- wildcard: _
    | PRest Metadata Symbol                -- variadic: &rest x

  ||| Constructor declaration in a deftype.
  public export
  record ConDecl where
    constructor MkConDecl
    meta  : Metadata
    name  : Symbol
    ty : Expr

  ||| Surface-level expression type.
  public export
  data Expr
    = Sym       Metadata Symbol
    | Lit       Metadata Literal
    | Hole      Metadata Name
    | App       Metadata Expr Expr
    | Lam       Metadata (List Pattern) Expr
    | Pi        Metadata (List Pattern) Expr
    | Let       Metadata (List (Pattern, Expr)) Expr
    | Def       Metadata Symbol Expr
    | DefType   Metadata Symbol (List Pattern) (List ConDecl)
    | Case      Metadata Expr (List (Pattern, Expr))
    | Universe  Metadata Level
    | Sigma     Metadata (List Pattern) Expr
    | IdType    Metadata Expr Expr
    | Refl      Metadata
    | Keyword       Metadata Name
    | Seq           Metadata (List Expr)
    | Quote         Metadata Expr
    | Quasiquote    Metadata Expr
    | Unquote       Metadata Expr
    | UnquoteSplice Metadata Expr


-------------------------------------------------------------------------------
-- HasMetadata instances
-------------------------------------------------------------------------------
mutual
  public export
  HasMetadata Pattern where
    metadata (PVar m _)    = m
    metadata (PCon m _ _)  = m
    metadata (PWild m)     = m
    metadata (PRest m _)   = m

  public export
  HasMetadata ConDecl where
    metadata c = c.meta

  public export
  HasMetadata Expr where
    metadata (Sym m _)          = m
    metadata (Lit m _)          = m
    metadata (Hole m _)         = m
    metadata (App m _ _)        = m
    metadata (Lam m _ _)        = m
    metadata (Pi m _ _)         = m
    metadata (Let m _ _)        = m
    metadata (Def m _ _)        = m
    metadata (DefType m _ _ _)  = m
    metadata (Case m _ _)       = m
    metadata (Universe m _)     = m
    metadata (Sigma m _ _)      = m
    metadata (IdType m _ _)     = m
    metadata (Refl m)           = m
    metadata (Keyword m _)      = m
    metadata (Seq m _)          = m
    metadata (Quote m _)        = m
    metadata (Quasiquote m _)   = m
    metadata (Unquote m _)      = m
    metadata (UnquoteSplice m _) = m


-------------------------------------------------------------------------------
-- Show instances
-------------------------------------------------------------------------------
%default covering
mutual
  showSymbol : Symbol -> String
  showSymbol (MkSymbol name Nothing Many)  = name
  showSymbol (MkSymbol name Nothing q)     = "(: \{name} _ \{show q})"
  showSymbol (MkSymbol name (Just ty) Many) = "(: \{name} \{showExpr ty})"
  showSymbol (MkSymbol name (Just ty) q)   = "(: \{name} \{showExpr ty} \{show q})"

  showPattern : Pattern -> String
  showPattern (PVar _ s)     = showSymbol s
  showPattern (PCon _ c [])  = c
  showPattern (PCon _ c ps)  = "(\{c} \{unwords (map showPattern ps)})"
  showPattern (PWild _)      = "_"
  showPattern (PRest _ s)    = "&rest \{showSymbol s}"

  showConDecl : ConDecl -> String
  showConDecl c = "(: \{showSymbol c.name} \{showExpr c.ty})"

  showLetBinding : (Pattern, Expr) -> String
  showLetBinding (p, v) = "\{showPattern p} \{showExpr v}"

  showClause : (Pattern, Expr) -> String
  showClause (p, body) = "[\{showPattern p} \{showExpr body}]"

  showExpr : Expr -> String
  showExpr (Sym _ s)            = showSymbol s
  showExpr (Lit _ l)            = show l
  showExpr (Hole _ n)           = "?\{n}"
  showExpr (App _ f x)          = "(\{showExpr f} \{showExpr x})"
  showExpr (Lam _ ps body)      = "(λ [\{unwords (map showPattern ps)}] \{showExpr body})"
  showExpr (Pi _ ps body)       = "(∀ [\{unwords (map showPattern ps)}] \{showExpr body})"
  showExpr (Let _ bs body)      = "(let [\{unwords (map showLetBinding bs)}] \{showExpr body})"
  showExpr (Def _ s v)          = "(def \{showSymbol s} \{showExpr v})"
  showExpr (DefType _ s ps cs)  = "(deftype \{showSymbol s} \{unwords (map showPattern ps)} \{unwords (map showConDecl cs)})"
  showExpr (Case _ e cs)        = "(case \{showExpr e} \{unwords (map showClause cs)})"
  showExpr (Universe _ n)       = "(universe \{show n})"
  showExpr (Sigma _ ps body)    = "(∃ [\{unwords (map showPattern ps)}] \{showExpr body})"
  showExpr (IdType _ a b)       = "(≡ \{showExpr a} \{showExpr b})"
  showExpr (Refl _)             = "refl"
  showExpr (Keyword _ k)        = ":\{k}"
  showExpr (Seq _ xs)           = "[\{unwords (map showExpr xs)}]"
  showExpr (Quote _ e)          = "'\{showExpr e}"
  showExpr (Quasiquote _ e)     = "`\{showExpr e}"
  showExpr (Unquote _ e)        = ",\{showExpr e}"
  showExpr (UnquoteSplice _ e)  = ",@\{showExpr e}"

  public export covering
  Show Symbol where show = showSymbol

  public export covering
  Show Pattern where show = showPattern

  public export covering
  Show ConDecl where show = showConDecl

  public export covering
  Show Expr where show = showExpr
