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

  toApp : Metadata -> Expr -> List Syntax -> Result Expr
  toApp m f [] = ok f
  toApp m f (x :: xs) = do
    x' <- toExpr x
    toApp m (App m f x') xs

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
  -- General application: (f x y z) → App (App (App f x) y) z
  toExpr (SList m (f :: args)) = do
    f' <- toExpr f
    toApp m f' args
  -- Atoms
  toExpr (SSymbol m "refl") = ok (Refl m)
  toExpr (SSymbol m name) =
    if isPrefixOf "?" name
      then ok (Hole m (substr 1 (length name) name))
      else ok (Sym m (MkSymbol name Nothing Many))
  toExpr (SNumber m (I64 n)) = ok (Lit m (LitInt n))
  toExpr (SString m s) = ok (Lit m (LitStr s))
  toExpr (SFloat m d) = ok (Lit m (LitFloat d))

  -- Invalid in expression and TODOs
  toExpr (SSeq m _) = failure m MalformedSpecialForm
    "Vector literal [...] is not valid in expression position"
  toExpr (SQuote m _) = failure m NotImplemented "Quote is not yet supported"
  toExpr (SQuasiquote m _) = failure m NotImplemented "Quasiquote is not yet supported"
  toExpr (SUnquote m _) = failure m NotImplemented "Unquote is not yet supported"
  toExpr (SUnquoteSplice m _) = failure m NotImplemented "Splice is not yet supported"
  toExpr (SKeyword m k) = failure m MalformedSpecialForm
    "Keyword :\{k} is not valid in expression position"
