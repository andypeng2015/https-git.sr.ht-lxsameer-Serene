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
module Serene.HighLevel.Passes

import Data.List
import Data.List1
import Serene.Core.Metadata
import Serene.Core.Errors
import Serene.Core.Result
import Serene.Pipeline
import Serene.Reader
import Serene.HighLevel.Expr
import Serene.HighLevel.Env

-------------------------------------------------------------------------------
-- Surface syntax conventions
-------------------------------------------------------------------------------
-- Special forms:
--
--   (->     A B)                      Non-dependent function type (sugar for Π _ A B)
--   (Π      binder codomain)          Dependent pi type
--   (Π      [b1 b2 ...] codomain)     Dependent pi type, multiple binders (nested)
--   (fn     binder body)              Lambda abstraction
--   (fn     [b1 b2 ...] body)         Lambda, multiple binders (curried)
--   (Σ      binder domSnd)            Sigma type — dependent pair
--   (cons   a b)                      Pair constructor
--   (car    p)                        First projection
--   (cdr    p)                        Second projection
--   (:      expr ty)                  Type annotation
--   (let    [b1 v1 b2 v2 ...] body)   Let bindings (binder-value pairs in SSeq)
--   (case   scrutinee [p b] ...)      Case / pattern match, arms are SSeq
--   (induction  Ctor ...)             Inductive type body; bare Ctor is shorthand for [Ctor Self]
--   (Type   n)                        Universe at level n
--   (≡      A a b)                    Propositional equality type
--   (subst  motive prf val)           Substitution / transport
--
-- Bare symbols:
--   ?        Anonymous hole
--   ?name    Named hole  (e.g. ?foo, ?bar)
--   _        Wildcard — only valid in pattern position
--   Type     Universe 0  (shorthand for (Type 0))
--   refl     Reflexivity proof
--   other    Atom — scope checker will resolve to TyCon / DataCon later
--
-- Annotation:
--   (: expr ty)        type annotation — "expr has type ty"
--   (: expr ty 0)      erased quantity
--   (: expr ty 1)      linear quantity
--
-- Binder positions (fn/let: bare symbol = name; Π/Σ: bare symbol = type):
--   fn/let:  name      binds name, type inferred
--   Π/Σ:    ty         anonymous binder (_), ty is the type
--   both:   (: n ty)   named binder with explicit type
--   both:   (: n ty q) named binder with quantity
--
-- Case alternative form:
--   [pattern body]
--
-- Pattern forms:
--   _                  Wildcard
--   name               Variable binding
--   42 / 3.14 / "s"   Literal
--   (Con p1 p2 ...)    Constructor with sub-patterns

-------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------


-- True if a Syntax node is an SSeq
isSSeq : Syntax -> Bool
isSSeq (SSeq _ _) = True
isSSeq _          = False

-- True if a Syntax node is a typed binder: a bare symbol or (: name ty [q])
isBinder : Syntax -> Bool
isBinder (SSymbol _ _)                    = True
isBinder (SList _ (SSymbol _ ":" :: _))   = True
isBinder (SList _ (SSymbol _ "the" :: _)) = True
isBinder _                                = False

-- Right-fold a non-empty list of already-lowered types into nested non-dependent
-- Pi types.  Each arrow binder gets a fresh wildcard name since the domain is
-- not named — it is not a dependent function type.
--   foldArrow m [A, B, C]  =  Pi _ A (Pi _ B C)
foldArrow : Metadata -> List Expr -> Result Expr
foldArrow m [a, b]      = ok (Pi m (MkBinder m Many (mkName "_") a) b)
foldArrow m (a :: rest) = do
  rest' <- foldArrow m rest
  ok (Pi m (MkBinder m Many (mkName "_") a) rest')
foldArrow m _ =
  failure m MalformedSpecialForm
    "(-> A B ...) expects at least two type arguments"

-- Build a Level from a non-negative integer
natToLevel : Nat -> Level
natToLevel Z     = LZero
natToLevel (S k) = LSucc (natToLevel k)

-------------------------------------------------------------------------------
-- Lowering  (mutually recursive)
-------------------------------------------------------------------------------

mutual
  -- | Parse a binder in fn/let position.
  -- A bare symbol is a variable name with inferred type.
  -- An annotation (: name ty [q]) provides an explicit type (and optional quantity).
  parseBinder : Syntax -> Result Binder
  parseBinder (SSymbol m n) =
    ok (MkBinder m Many (mkName n) (Hole m Nothing))
  parseBinder (SList m [SSymbol _ ":", SSymbol _ n, ty]) = do
    ty' <- lower ty
    ok (MkBinder m Many (mkName n) ty')
  parseBinder (SList m [SSymbol _ ":", SSymbol _ n, ty, SNumber _ (I64 0)]) = do
    ty' <- lower ty
    ok (MkBinder m Zero (mkName n) ty')
  parseBinder (SList m [SSymbol _ ":", SSymbol _ n, ty, SNumber _ (I64 1)]) = do
    ty' <- lower ty
    ok (MkBinder m One (mkName n) ty')
  parseBinder (SList m [SSymbol _ "the", ty, SSymbol _ n]) = do
    ty' <- lower ty
    ok (MkBinder m Many (mkName n) ty')
  parseBinder (SList m [SSymbol _ "the", ty, SSymbol _ n, SNumber _ (I64 0)]) = do
    ty' <- lower ty
    ok (MkBinder m Zero (mkName n) ty')
  parseBinder (SList m [SSymbol _ "the", ty, SSymbol _ n, SNumber _ (I64 1)]) = do
    ty' <- lower ty
    ok (MkBinder m One (mkName n) ty')
  parseBinder s =
    failure (metadata s) MalformedSpecialForm
      "binder must be 'name', '(: name ty)', or '(: name ty q)'"

  -- | Parse a binder in Π/Σ position.
  -- A bare expression is a type; the binder name is anonymous (_).
  -- An annotation (: name ty [q]) names the binder for dependent use.
  parseTypeBinder : Syntax -> Result Binder
  parseTypeBinder (SSymbol m n) = do
    ty <- lower (SSymbol m n)
    ok (MkBinder m Many (mkName "_") ty)
  parseTypeBinder s = parseBinder s

  -- | Parse a case alternative: [pattern body]
  parseCaseAlt : Syntax -> Result CaseAlt
  parseCaseAlt (SSeq m [pat, body]) = do
    pat'  <- parsePattern pat
    body' <- lower body
    ok (MkCaseAlt m pat' body')
  parseCaseAlt s =
    failure (metadata s) MalformedPattern
      "case alternative must be '[pattern body]'"

  -- | Parse a pattern.
  parsePattern : Syntax -> Result Pattern
  parsePattern (SSymbol _ "_")            = ok PWild
  parsePattern (SSymbol _ n)              = ok (PVar (mkName n))
  parsePattern (SNumber _ (I64 n))        = ok (PLit (LitI64 n))
  parsePattern (SFloat  _ d)              = ok (PLit (LitF64 d))
  parsePattern (SString _ s)              = ok (PLit (LitString s))
  parsePattern (SUnquote _ e) = do
    e' <- lower e
    ok (PComputed e')
  parsePattern (SList _ (SSymbol _ c :: ps)) = do
    ps' <- traverse parsePattern ps
    ok (PCon (mkName c) ps')
  parsePattern s =
    failure (metadata s) MalformedPattern
      "invalid pattern — expected a variable, literal, wildcard, or constructor application"

  -- | Parse a universe level from a non-negative integer literal.
  parseLevel : Syntax -> Result Level
  parseLevel (SNumber _ (I64 n)) =
    if n < 0
      then failure absurdMetadata MalformedSpecialForm
             "universe level must be a non-negative integer"
      else ok (natToLevel (cast n))
  parseLevel s =
    failure (metadata s) MalformedSpecialForm
      "universe level must be a non-negative integer literal"

  -- | Parse alternating (SSeq patterns, body) pairs from a fn argument list.
  -- The return type `List (List Pattern, Expr)` is a list of clauses, where
  -- each clause is a pair of:
  --   - `List Pattern` : the patterns for that clause, one per argument position
  --                      (e.g. [Zero, PVar "m"] for the clause `[Zero m] body`)
  --   - `Expr`         : the body expression to evaluate when the patterns match
  -- Each clause corresponds to one `[patterns] body` pair in the source `fn`.
  parseFnClauses : Metadata -> List Syntax -> Result (List (List Pattern, Expr))
  parseFnClauses _ [] = ok []
  parseFnClauses m (SSeq _ pats :: body :: rest) = do
    pats' <- traverse parsePattern pats
    body' <- lower body
    rest' <- parseFnClauses m rest
    ok ((pats', body') :: rest')
  parseFnClauses m _ =
    failure m MalformedSpecialForm
      "fn clauses must alternate [patterns] body"

  -- | Desugar multi-pattern fn clauses into nested LamCases (column by column).
  -- All clauses must have the same arity. Each column becomes one LamCase layer.
  desugarFnClauses : Metadata -> List (List Pattern, Expr) -> Result Expr
  desugarFnClauses m [] =
    failure m MalformedSpecialForm "fn must have at least one clause"
  desugarFnClauses m clauses@((firstPats, _) :: _) =
    let arity = length firstPats
    in if not (all (\c => length (fst c) == arity) clauses)
       then failure m MalformedSpecialForm
              "all fn clauses must have the same number of patterns"
       else case arity of
         Z => case clauses of
                [([], body)] => ok body
                _ => failure m MalformedSpecialForm
                       "overlapping fn clauses with no patterns"
         _ => do
           arms <- traverse (desugarArm m) clauses
           ok (LamCase m arms)

  desugarArm : Metadata -> (List Pattern, Expr) -> Result (Pattern, Expr)
  desugarArm m ([], body)    = ok (PWild, body)
  desugarArm m ([p], body)   = ok (p, body)
  desugarArm m (p :: rest, body) = do
    body' <- desugarFnClauses m [(rest, body)]
    ok (p, body')

  -- | Fold a list of binders into nested expressions using the given constructor.
  -- The `parse` argument selects the binder parser: `parseTypeBinder` for Π/Σ,
  -- `parseBinder` for fn/let.
  foldBinders : (Syntax -> Result Binder)
                -> (Metadata -> Binder -> Expr -> Expr)
                -> Metadata -> List Syntax -> Expr -> Result Expr
  foldBinders _     _    m []          acc = ok acc
  foldBinders parse wrap m (b :: rest) acc = do
    acc'   <- foldBinders parse wrap m rest acc
    binder <- parse b
    ok (wrap m binder acc')

  -- | Fold a list of (binder, rhs) pairs into nested Let bindings.
  foldLet : Metadata -> List Syntax -> Expr -> Result Expr
  foldLet m [] body = ok body
  foldLet m (b :: v :: rest) body = do
    body'  <- foldLet m rest body
    binder <- parseBinder b
    v'     <- lower v
    ok (Let m binder v' body')
  foldLet m _ _ =
    failure m MalformedSpecialForm
      "let bindings must come in binder-value pairs: [(: x Ty) val ...]"

  -- | Parse one constructor entry inside an (induction ...) form.
  --     X       — shorthand for [X Self]: nullary constructor of this type
  --     [X ty]  — constructor X with explicit type ty
  lowerInductiveCtor : Syntax -> Result (Name, Expr)
  lowerInductiveCtor (SSymbol m n) =
    ok (mkName n, Atom m (mkName "Self"))
  lowerInductiveCtor (SSeq _ [SSymbol _ n, ty]) = do
    ty' <- lower ty
    ok (mkName n, ty')
  lowerInductiveCtor s =
    failure (metadata s) MalformedSpecialForm
      "induction constructor must be 'Name' (shorthand for [Name Self]) or '[Name type]'"

  -- | Lower a single `Syntax` node to a high-level `Expr`.
  lower : Syntax -> Result Expr

  -- Literals
  lower (SNumber m (I64 n)) = ok (Lit m (LitI64 n))
  lower (SFloat  m d)       = ok (Lit m (LitF64 d))
  lower (SString m s)       = ok (Lit m (LitString s))
  lower (SKeyword m s)      = ok (Lit m (LitKeyword s))

  -- Bare symbols
  lower (SSymbol m "Type") = ok (Universe m LZero)
  lower (SSymbol m "refl") = ok (Refl m)
  lower (SSymbol m s)      = case unpack s of
    ['?']                  => ok (Hole m Nothing)
    ('?' :: rest@(_ :: _)) => ok (Hole m (Just (mkName (pack rest))))
    _                      => ok (Atom m (mkName s))

  -- SSeq in expression position is not yet supported
  lower (SSeq m _) =
    failure m NotImplemented
      "sequence literals are not yet supported in expression position"

  -- Quote / quasiquote / unquote: not yet supported (macro expansion handles these)
  lower (SQuote m _) =
    failure m NotImplemented "quote is not yet supported outside macro expansion"

  lower (SQuasiquote m _) =
    failure m NotImplemented "quasiquote is not yet supported outside macro expansion"

  lower (SUnquote m _) =
    failure m NotImplemented "unquote outside quasiquote"

  lower (SUnquoteSplice m _) =
    failure m NotImplemented "unquote-splice outside quasiquote"

  -- Empty list
  lower (SList m []) =
    failure m MalformedSpecialForm "Unlike other lisps, empty list is not a valid expression in Serene"

  -- (Type n)  — universe at explicit level
  lower (SList m (SSymbol _ "Type" :: args)) =
    case args of
      [lvl] => map (Universe m) (parseLevel lvl)
      _     => failure m MalformedSpecialForm
                 "(Type n) expects exactly one level argument"

  -- (-> A B ...)  — non-dependent function type, right-associative
  -- (-> A B)     =  Π _ A B
  -- (-> A B C)   =  Π _ A (Π _ B C)
  lower (SList m (SSymbol _ "->" :: args)) =
    case args of
      (_ :: _ :: _) => do
        tys <- traverse lower args
        foldArrow m tys
      _ => failure m MalformedSpecialForm
             "(-> A B ...) expects at least two type arguments"

  -- (Π binder codomain)        — dependent pi type, single binder
  -- (Π [b1 b2 ...] codomain)   — dependent pi type, multiple binders (nested)
  lower (SList m (SSymbol _ "Π" :: args)) =
    case args of
      [SSeq _ binders@(_ :: _), cod] => do
        cod' <- lower cod
        foldBinders parseTypeBinder Pi m binders cod'
      [binderSyn, cod] => do
        binder <- parseTypeBinder binderSyn
        cod'   <- lower cod
        ok (Pi m binder cod')
      _ => failure m MalformedSpecialForm
             "(Π binder codomain) or (Π [b1 b2 ...] codomain)"

  -- (fn (: x ty q) body)                — single explicit binder
  -- (fn [(: x ty) ...] body)            — multiple explicit binders (curried via foldBinders)
  -- (fn [p1 p2] body)                   — single-clause pattern match
  -- (fn [p1 p2] body1 [q1 q2] body2)   — multi-clause pattern match (desugared to nested LamCase)
  lower (SList m (SSymbol _ "fn" :: args)) =
    case args of
      -- Non-SSeq first arg: single explicit binder
      [binderSyn, body] =>
        case binderSyn of
          -- SSeq of all binders: typed multi-binder form
          SSeq _ elems =>
            if all isBinder elems
              then do
                body' <- lower body
                foldBinders parseBinder Lam m elems body'
              -- SSeq with patterns: single-clause pattern form
              else do
                clauses <- parseFnClauses m [binderSyn, body]
                desugarFnClauses m clauses
          -- Non-SSeq: single explicit binder
          _ => do
            binder <- parseBinder binderSyn
            body'  <- lower body
            ok (Lam m binder body')
      -- Multiple SSeq+body pairs: multi-clause pattern form
      _ => do
        clauses <- parseFnClauses m args
        desugarFnClauses m clauses

  -- (Σ binder domCdr)  — Sigma type
  lower (SList m (SSymbol _ "Σ" :: args)) =
    case args of
      [binderSyn, domCdr] => do
        binder <- parseTypeBinder binderSyn
        domCdr' <- lower domCdr
        ok (Sigma m binder domCdr')
      _ => failure m MalformedSpecialForm
             "(Σ binder domCdr) expects exactly two arguments"

  -- (cons a b)  — Pair constructor
  lower (SList m (SSymbol _ "cons" :: args)) =
    case args of
      [a, b] => do
        a' <- lower a
        b' <- lower b
        ok (Cons m a' b')
      _ => failure m MalformedSpecialForm "(cons a b) expects exactly two arguments"

  -- (car p)  — First projection
  lower (SList m (SSymbol _ "car" :: args)) =
    case args of
      [p] => map (Car m) (lower p)
      _   => failure m MalformedSpecialForm "(car p) expects exactly one argument"

  -- (cdr p)  — Second projection
  lower (SList m (SSymbol _ "cdr" :: args)) =
    case args of
      [p] => map (Cdr m) (lower p)
      _   => failure m MalformedSpecialForm "(cdr p) expects exactly one argument"

  -- (: expr ty)    — Type annotation, unrestricted
  -- (: expr ty q)  — Type annotation with subject quantity
  lower (SList m (SSymbol _ ":" :: args)) =
    case args of
      [expr, ty] => do
        expr' <- lower expr
        ty'   <- lower ty
        ok (Ann m Many expr' ty')
      [expr, ty, SNumber _ (I64 0)] => do
        expr' <- lower expr
        ty'   <- lower ty
        ok (Ann m Zero expr' ty')
      [expr, ty, SNumber _ (I64 1)] => do
        expr' <- lower expr
        ty'   <- lower ty
        ok (Ann m One expr' ty')
      _ => failure m MalformedSpecialForm
             "(: expr ty) or (: expr ty q)"

  -- (the ty expr)    — Type annotation synonym (reversed argument order)
  -- (the ty expr q)  — Type annotation with quantity
  lower (SList m (SSymbol _ "the" :: args)) =
    case args of
      [ty, expr] => do
        expr' <- lower expr
        ty'   <- lower ty
        ok (Ann m Many expr' ty')
      [ty, expr, SNumber _ (I64 0)] => do
        expr' <- lower expr
        ty'   <- lower ty
        ok (Ann m Zero expr' ty')
      [ty, expr, SNumber _ (I64 1)] => do
        expr' <- lower expr
        ty'   <- lower ty
        ok (Ann m One expr' ty')
      _ => failure m MalformedSpecialForm
             "(the ty expr) or (the ty expr q)"

  -- (let [b1 v1 b2 v2 ...] body)  — let bindings via SSeq, single or multiple
  lower (SList m (SSymbol _ "let" :: args)) =
    case args of
      [SSeq _ pairs@(_ :: _ :: _), body] => do
        body' <- lower body
        foldLet m pairs body'
      _ => failure m MalformedSpecialForm
             "(let [b1 v1 ...] body) — bindings must be a non-empty SSeq of binder-value pairs"

  -- (case scrutinee alt...)  — Pattern matching
  lower (SList m (SSymbol _ "case" :: scrutinee :: alts@(_ :: _))) = do
    scrutinee' <- lower scrutinee
    alts'      <- traverse parseCaseAlt alts
    ok (Case m scrutinee' alts')
  lower (SList m (SSymbol _ "case" :: _)) =
    failure m MalformedSpecialForm
      "(case scrutinee alt...) requires a scrutinee and at least one alternative"

  -- (≡ A a b)  — Propositional equality type
  lower (SList m (SSymbol _ "≡" :: args)) =
    case args of
      [ty, a, b] => do
        ty' <- lower ty
        a'  <- lower a
        b'  <- lower b
        ok (EqTy m ty' a' b')
      _ => failure m MalformedSpecialForm
             "(≡ A a b) expects exactly three arguments"

  -- (subst motive prf val)  — Transport along equality
  lower (SList m (SSymbol _ "subst" :: args)) =
    case args of
      [mot, prf, v] => do
        mot' <- lower mot
        prf' <- lower prf
        v'   <- lower v
        ok (Subst m mot' prf' v')
      _ => failure m MalformedSpecialForm
             "(subst motive prf val) expects exactly three arguments"

  -- (induction ctor ...)  — inductive type body (first-class type expression)
  -- Bare symbol X is shorthand for [X Self], meaning the ctor type is Self-referential.
  lower (SList m (SSymbol _ "induction" :: ctorSyns)) = do
    ctors <- traverse lowerInductiveCtor ctorSyns
    ok (Inductive m ctors)

  -- (lazy expr)  — deferred evaluation
  lower (SList m [SSymbol _ "lazy", e]) = do
    e' <- lower e
    ok (ELazy m e')
  lower (SList m (SSymbol _ "lazy" :: _)) =
    failure m MalformedSpecialForm "(lazy expr) expects exactly one argument"

  -- (force expr)  — force evaluation of a lazy value
  lower (SList m [SSymbol _ "force", e]) = do
    e' <- lower e
    ok (EForce m e')
  lower (SList m (SSymbol _ "force" :: _)) =
    failure m MalformedSpecialForm "(force expr) expects exactly one argument"

  -- Function application: (f arg1 arg2 ...)
  lower (SList m [_]) =
    failure m MalformedSpecialForm
      "a single-element list is not valid — zero-argument calls don't exist in Serene, did you mean to just reference the value directly?"
  lower (SList m (fn :: args@(_ :: _))) = do
    fn'   <- lower fn
    args' <- traverse lower args
    ok (foldl (App m) fn' args')

-------------------------------------------------------------------------------
-- Top-level declaration lowering
-------------------------------------------------------------------------------

-- | Lower a top-level surface form to a `Decl`.
--
-- Recognised forms:
--
--   (def (: name ty [q]) body)
--     — value / function definition; if body is an (induction ...) form,
--       the declaration is promoted to a DDefType automatically.
--
-- Anything else is an error: all other surface forms must appear inside
-- expressions, not at the top level.
lowerDecl : Syntax -> Result Decl

lowerDecl (SList m (SSymbol _ "def" :: args)) =
  case args of
    [binderSyn, bodySyn] => do
      binder <- parseBinder binderSyn
      body'  <- lower bodySyn
      -- If the body is an inductive type body, promote to DDefType.
      -- The kind is taken from the binder's type annotation.
      case body' of
        Inductive _ ctors =>
          let (MkBinder _ _ tyName kind) = binder
          in ok (DDefType m (MkTypeDecl tyName kind ctors))
        _ => ok (DDef m binder body')
    _ => failure m MalformedSpecialForm
           "(def (: name ty) body)"

lowerDecl s =
  failure (metadata s) MalformedSpecialForm
    "top-level form must be (def ...)"

-------------------------------------------------------------------------------
-- Public passes
-------------------------------------------------------------------------------

||| Lower a single surface `Syntax` node to a high-level `Expr`.
public export
lowerExprPass : Pass Syntax Expr
lowerExprPass = MkPass lower

||| Lower a list of top-level surface `Syntax` nodes to a list of `Decl`s.
public export
lowerProgramPass : Pass (List Syntax) (List Decl)
lowerProgramPass = MkPass (traverse lowerDecl)
