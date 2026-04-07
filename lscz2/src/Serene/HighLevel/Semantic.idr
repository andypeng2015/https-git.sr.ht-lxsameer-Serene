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
module Serene.HighLevel.Semantic

import Data.List
import Data.Nat
import Data.String

import Serene.Core
import Serene.Reader
import Serene.HighLevel.Expression

%default covering


toQuantity : Syntax -> Result Quantity
toQuantity (SNumber _ (I64 0)) = ok Zero
toQuantity (SNumber _ (I64 1)) = ok One
toQuantity stx = failure (metadata stx) MalformedSpecialForm
  "Expected quantity (0, 1), got: \{show stx}"

mutual
  toSymbol : Syntax -> Result Symbol
  toSymbol (SSymbol _ name) = ok (MkSymbol name Nothing Many)
  toSymbol (SList _ [SSymbol _ ":", SSymbol _ name, ty]) = do
    ty' <- toExpr ty
    ok (MkSymbol name (Just ty') Many)
  toSymbol (SList _ [SSymbol _ ":", SSymbol _ name, ty, q]) = do
    ty' <- toExpr ty
    q'  <- toQuantity q
    ok (MkSymbol name (Just ty') q')
  toSymbol stx = failure (metadata stx) MalformedSpecialForm
    "Expected symbol or (: name type), got: \{show stx}"


  toPattern : Syntax -> Result Pattern
  toPattern (SSymbol m "_") = ok (PWild m)
  toPattern s@(SSymbol m _) = do
    sym <- toSymbol s
    ok (PVar m sym)
  toPattern s@(SList m ((SSymbol _ ":") :: params)) = do
    sym <- toSymbol s
    ok (PVar m sym)
  toPattern (SList m [SSymbol _ "&rest", rest]) = do
    sym <- toSymbol rest
    ok (PRest m sym)
  toPattern (SList m (SSymbol _ con :: args)) = do
    args' <- traverse toPattern args
    ok (PCon m con args')
  toPattern stx = failure (metadata stx) MalformedSpecialForm
    "Expected pattern, got: \{show stx}"
  toPatterns : Syntax -> Result (List Pattern)
  toPatterns (SSeq _ elems) = traverse toPattern elems
  toPatterns stx = failure (metadata stx) MalformedSpecialForm
    "Expected parameter vector [...], got: \{show stx}"

  toConDecl : Syntax -> Result ConDecl
  toConDecl s@(SList m [SSymbol _ ":", _, _]) = do
    sym <- toSymbol s
    case sym of
      MkSymbol name (Just ty) _ => ok (MkConDecl m sym ty)
      _ => failure m MalformedSpecialForm
        "Constructor declaration requires a type annotation"
  toConDecl stx = failure (metadata stx) MalformedSpecialForm
    "Expected constructor declaration (: Name Type), got: \{show stx}"

  toArrow : Metadata -> List Syntax -> Result Expr
  toArrow m [] = failure m MalformedSpecialForm "-> requires at least two arguments"
  toArrow m [x] = toExpr x
  toArrow m (x :: rest) = do
    x' <- toExpr x
    rest' <- toArrow m rest
    let anon = PVar m (MkSymbol "_" (Just x') Many)
    ok (Pi m [anon] rest')

  toExpr : Syntax -> Result Expr
  toExpr (SList m []) = failure m MalformedSpecialForm
    "Empty list is not a valid expression"

  -- Annotated symbols
  toExpr (SList m [SSymbol _ ":", SSymbol _ name, ty]) = do
    ty' <- toExpr ty
    ok (Sym m (MkSymbol name (Just ty') Many))
  toExpr (SList m [SSymbol _ ":", SSymbol _ name, ty, q]) = do
    ty' <- toExpr ty
    q'  <- toQuantity q
    ok (Sym m (MkSymbol name (Just ty') q'))
  toExpr (SList m (SSymbol _ ":" :: _)) = failure m MalformedSpecialForm
    "Expected (: name type) or (: name type quantity)"

  -- Lambda: (λ [params] body)
  toExpr (SList m [SSymbol _ "λ", params, body]) = do
    ps    <- toPatterns params
    body' <- toExpr body
    ok (Lam m ps body')
  toExpr (SList m (SSymbol _ "λ" :: _)) = failure m MalformedSpecialForm
    "Expected (λ [params] body)"

  -- Forall / Pi: (∀ [params] body)
  toExpr (SList m [SSymbol _ "∀", params, body]) = do
    ps    <- toPatterns params
    body' <- toExpr body
    ok (Pi m ps body')
  toExpr (SList m (SSymbol _ "∀" :: _)) = failure m MalformedSpecialForm
    "Expected (∀ [params] body)"

  -- Exists / Sigma: (∃ [params] body)
  toExpr (SList m [SSymbol _ "∃", params, body]) = do
    ps    <- toPatterns params
    body' <- toExpr body
    ok (Sigma m ps body')
  toExpr (SList m (SSymbol _ "∃" :: _)) = failure m MalformedSpecialForm
    "Expected (∃ [params] body)"
  -- Arrow: (-> A B ...) desugars to nested Pi with anonymous binders
  toExpr (SList m (SSymbol _ "->" :: args)) = toArrow m args
  -- Def: (def symbol value)
  toExpr (SList m [SSymbol _ "def", name, value]) = do
    sym <- toSymbol name
    val <- toExpr value
    ok (Def m sym val)
  toExpr (SList m (SSymbol _ "def" :: _)) = failure m MalformedSpecialForm
    "Expected (def name value)"
  -- DefType: (deftype name params... (: Con Type) ...)
  toExpr (SList m (SSymbol _ "deftype" :: name :: rest)) = do
    sym <- toSymbol name
    let (paramStxs, conStxs) = span (not . isConDecl) rest
    params <- traverse toPattern paramStxs
    cons   <- traverse toConDecl conStxs
    ok (DefType m sym params cons)
    where
      isConDecl : Syntax -> Bool
      isConDecl (SList _ [SSymbol _ ":", _, _]) = True
      isConDecl _ = False
  toExpr (SList m [SSymbol _ "deftype"]) = failure m MalformedSpecialForm
    "Expected (deftype name ...)"
  toExpr (SList m ((SSymbol x str) :: xs)) = ?a_15
  toExpr (SList m ((SList x ys) :: xs)) = ?a_13
  toExpr (SList m ((SSeq x ys) :: xs)) = ?a_14
  toExpr (SList m ((SFloat x dbl) :: xs)) = ?a_16
  toExpr (SList m ((SString x str) :: xs)) = ?a_17
  toExpr (SList m ((SNumber x y) :: xs)) = ?a_18
  toExpr (SList m ((SQuote x y) :: xs)) = ?a_19
  toExpr (SList m ((SQuasiquote x y) :: xs)) = ?a_20
  toExpr (SList m ((SUnquote x y) :: xs)) = ?a_21
  toExpr (SList m ((SUnquoteSplice x y) :: xs)) = ?a_22
  toExpr (SList m ((SKeyword x str) :: xs)) = ?a_23
  toExpr (SList m xs) = ?rest
  toExpr (SSeq x xs) = ?a_1
  toExpr (SSymbol x str) = ?a_2
  toExpr (SFloat x dbl) = ?a_3
  toExpr (SString x str) = ?a_4
  toExpr (SNumber x y) = ?a_5
  toExpr (SQuote x y) = ?a_6
  toExpr (SQuasiquote x y) = ?a_7
  toExpr (SUnquote x y) = ?a_8
  toExpr (SUnquoteSplice x y) = ?a_9
  toExpr (SKeyword x str) = ?a_10
