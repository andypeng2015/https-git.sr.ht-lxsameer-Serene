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
module Serene.HighLevel.Expr

import Serene.Core.Metadata

%default total

-------------------------------------------------------------------------------
-- Name
-------------------------------------------------------------------------------

||| A name in the semantic IR.
|||
||| Before scope checking `unique` is `Nothing` — the name is exactly
||| as the user wrote it.  After scope checking every binder gets a
||| fresh `unique` index so that shadowed names stay distinct without
||| renaming the source text.
public export
record Name where
  constructor MkName
  text   : String
  unique : Maybe Nat

public export
Eq Name where
  (MkName t1 u1) == (MkName t2 u2) = t1 == t2 && u1 == u2

public export
Show Name where
  show (MkName t Nothing)  = t
  show (MkName t (Just n)) = "\{t}$\{show n}"

||| Construct a pre-scope-check name from a plain string.
public export
mkName : String -> Name
mkName s = MkName s Nothing

-------------------------------------------------------------------------------
-- Quantity  (Quantitative Type Theory)
-- Chek out https://bentnib.org/quantitative-type-theory.html
-------------------------------------------------------------------------------

||| Usage quantity on a binder, following Quantitative Type Theory.
|||
||| `Zero` — erased: the variable may only appear in types, not in
|||          runtime-relevant positions.
||| `One`  — linear: the variable must be used exactly once.
||| `Many` — unrestricted: the variable may be used any number of times.
public export
data Quantity = Zero | One | Many

public export
Eq Quantity where
  Zero == Zero = True
  One  == One  = True
  Many == Many = True
  _    == _    = False

public export
Show Quantity where
  show Zero = "0"
  show One  = "1"
  show Many = "ω"

-------------------------------------------------------------------------------
-- Universe level
-------------------------------------------------------------------------------

||| A universe-level expression.
|||
||| Serene has a cumulative hierarchy `Type 0 : Type 1 : Type 2 : …`.
||| Level variables support universe-polymorphic definitions.
public export
data Level
  = LZero             -- ^ The base level (0)
  | LSucc Level       -- ^ One above another level
  | LMax  Level Level -- ^ The larger of two levels
  | LVar  Name        -- ^ A level variable (for universe polymorphism)

-------------------------------------------------------------------------------
-- Literal
-------------------------------------------------------------------------------

||| Primitive literal values.
public export
data Literal
  = LitI64    Integer
  | LitF64    Double
  | LitString String
  | LitKeyword String

public export
Show Literal where
  show (LitI64 n)    = show n
  show (LitF64 d)    = show d
  show (LitString s) = show s
  show (LitKeyword s) = ":\{s}"

public export
Show Level where
  show LZero       = "0"
  show (LSucc l)   = "(S \{show l})"
  show (LMax a b)  = "(max \{show a} \{show b})"
  show (LVar n)    = show n

-------------------------------------------------------------------------------
-- Pattern
-------------------------------------------------------------------------------

-------------------------------------------------------------------------------
-- Pattern, Binder, Expr, and CaseAlt  (mutually recursive)
-------------------------------------------------------------------------------

mutual
  ||| A pattern in a case alternative.
  |||
  ||| Patterns are deliberately shallow: nested constructor patterns are
  ||| represented by nesting `PCon` nodes, not separately.
  public export
  data Pattern
    = PVar  Name                -- ^ Variable pattern — always matches, binds the name
    | PCon  Name (List Pattern) -- ^ Constructor pattern
    | PLit  Literal             -- ^ Literal pattern
    | PWild                     -- ^ Wildcard — matches anything, binds nothing
    | PComputed Expr            -- ^ Computed pattern: ,expr — evaluate and match against value

  ||| A typed, quantified name introduction.
  |||
  ||| Captures the three things that always travel together in a binding
  ||| position — the name being bound, its type, and its usage quantity.
  public export
  data Binder : Type where
    MkBinder : Metadata -> Quantity -> Name -> (ty : Expr) -> Binder

  ||| A case alternative: one arm of a `Case` expression.
  |||
  ||| Bound names introduced by the pattern are in scope in the body.
  public export
  data CaseAlt : Type where
    MkCaseAlt : Metadata -> Pattern -> Expr -> CaseAlt

  ||| The high-level semantic expression type for Serene.
  |||
  ||| This lives between the raw S-expression surface syntax
  ||| (`Serene.Reader.Syntax`) and Idris2's CoreTT. It makes the
  ||| semantics of the language explicit — binding structure, quantities,
  ||| universe levels, and eliminators — while still using source names.
  ||| So no de bruijn indecies in compare to the old lscz. Since Idris2's
  ||| CoreTT will handle those for us.
  public export
  data Expr : Type where
    ||| A reference to a local or top-level name.
    Atom : Metadata -> Name -> Expr
    ||| A primitive literal value.
    Lit : Metadata -> Literal -> Expr
    ||| The type of types at a given universe level.
    ||| `Universe meta LZero` corresponds to `Type 0`, the base universe.
    Universe : Metadata -> Level -> Expr
    ||| Dependent function type: (Π (: x domain q) codomain)
    Pi : Metadata -> Binder -> (codomain : Expr) -> Expr
    ||| Lambda abstraction: (fn (: x domain q) body)
    |||
    ||| The domain in the `Binder` may be a `Hole` when the type can be inferred.
    Lam : Metadata -> Binder -> (body : Expr) -> Expr
    ||| Function application: (f arg)
    App : Metadata -> (fn : Expr) -> (arg : Expr) -> Expr
    ||| Dependent pair type: (& (: x domCar) domCdr)
    |||
    ||| `x` may appear free in `domCdr`.
    Sigma : Metadata -> Binder -> (domCdr : Expr) -> Expr
    ||| Pair constructor
    Cons : Metadata -> Expr -> Expr -> Expr
    ||| First projection of a dependent pair.
    Car : Metadata -> Expr -> Expr
    ||| Second projection of a dependent pair.
    Cdr : Metadata -> Expr -> Expr
    ||| Let binding: (let (: x ty q) rhs body)
    |||
    ||| The `Binder` carries the name, type annotation, and quantity.
    ||| The type may be a `Hole` when it can be inferred.
    Let : Metadata -> Binder -> (rhs : Expr) -> (body : Expr) -> Expr
    ||| Explicit type annotation: (: expr ty) or (: expr ty q)
    |||
    ||| The optional quantity `q` is the subject quantity from QTT — it
    ||| describes how the annotated expression may be used.
    ||| Defaults to `Many` (unrestricted) when omitted.
    Ann : Metadata -> Quantity -> (expr : Expr) -> (ty : Expr) -> Expr
    ||| A reference to a type constructor (e.g. `List`, `Nat`, `Vec`).
    ||| Parameters are applied separately via `App`.
    TyCon : Metadata -> Name -> Expr
    ||| A reference to a data constructor (e.g. `Nil`, `Cons`, `Zero`).
    ||| Arguments are applied separately via `App`.
    DataCon : Metadata -> Name -> Expr
    ||| Case expression / pattern matching.
    |||
    ||| The scrutinee's type and the motive (return type family) are
    ||| determined during elaboration.
    Case : Metadata -> (scrutinee : Expr) -> List CaseAlt -> Expr
    ||| The propositional equality type: a ≡ b at type ty
    EqTy : Metadata -> (ty : Expr) -> (lhs : Expr) -> (rhs : Expr) -> Expr
    ||| The reflexivity proof: every value is equal to itself.
    Refl : Metadata -> Expr
    ||| In Idris's terminology:
    ||| Substitution / transport along an equality proof.
    |||
    ||| `Subst meta motive prf rhs` — given `prf : a ≡ b` and
    ||| `rhs : motive a`, produces `motive b`.
    Subst : Metadata -> (motive : Expr) -> (prf : Expr) -> (rhs : Expr) -> Expr
    ||| Pattern-matching lambda (single argument, always curried).
    |||
    ||| Each arm matches the single next argument against one pattern.
    ||| Multi-pattern `fn` clauses desugar into nested `LamCase`s during
    ||| lowering, preserving the fully-curried invariant.
    LamCase : Metadata -> List (Pattern, Expr) -> Expr
    ||| A hole or underscore to be filled in by the elaborator.
    |||
    ||| An optional name allows the same hole to appear in multiple
    ||| positions and be solved consistently (named holes).
    Hole : Metadata -> Maybe Name -> Expr
    ||| Deferred evaluation: (lazy expr)
    ELazy : Metadata -> Expr -> Expr
    ||| Force evaluation of a lazy value: (force expr)
    EForce : Metadata -> Expr -> Expr
    ||| An inductive type body.
    |||
    ||| Each entry is `(CtorName, ctorType)`. The special name `Self`
    ||| appearing in constructor types refers to the inductive type being
    ||| defined; it is resolved to the enclosing `def` name during scope
    ||| checking. A bare symbol `X` in the surface syntax is shorthand for
    ||| `[X Self]`.
    Inductive : Metadata -> List (Name, Expr) -> Expr


public export
HasMetadata Binder where
  metadata (MkBinder m _ _ _) = m

public export
HasMetadata Expr where
  metadata (Atom     m _)     = m
  metadata (Lit      m _)     = m
  metadata (Universe m _)     = m
  metadata (Pi       m _ _)   = m
  metadata (Lam      m _ _)   = m
  metadata (App      m _ _)   = m
  metadata (Sigma    m _ _)   = m
  metadata (Cons     m _ _)   = m
  metadata (Car      m _)     = m
  metadata (Cdr      m _)     = m
  metadata (Let      m _ _ _) = m
  metadata (Ann      m _ _ _) = m
  metadata (TyCon    m _)     = m
  metadata (DataCon  m _)     = m
  metadata (Case     m _ _)   = m
  metadata (EqTy     m _ _ _) = m
  metadata (Refl     m)       = m
  metadata (Subst    m _ _ _) = m
  metadata (LamCase  m _)     = m
  metadata (Hole     m _)     = m
  metadata (ELazy    m _)     = m
  metadata (EForce   m _)     = m
  metadata (Inductive m _)   = m

public export
HasMetadata CaseAlt where
  metadata (MkCaseAlt m _ _) = m

mutual
  public export covering
  Show Pattern where
    show PWild          = "_"
    show (PVar n)       = show n
    show (PLit l)       = show l
    show (PCon n [])    = show n
    show (PCon n ps)    = "(\{show n}\{concatMap (\p => " \{show p}") ps})"
    show (PComputed e)  = ",\{show e}"

  public export covering
  Show Binder where
    show (MkBinder _ q n ty) = "(: \{show n} \{show ty} \{show q})"

  public export covering
  Show CaseAlt where
    show (MkCaseAlt _ pat body) = "[\{show pat} \{show body}]"

  public export covering
  Show Expr where
    show (Atom     _ n)        = show n
    show (Lit      _ l)        = show l
    show (Universe _ LZero)    = "Type"
    show (Universe _ lv)       = "(Type \{show lv})"
    show (Pi       _ b cod)    = "(Π \{show b} \{show cod})"
    show (Lam      _ b body)   = "(fn \{show b} \{show body})"
    show (App      _ f a)      = "(\{show f} \{show a})"
    show (Sigma    _ b d)      = "(Σ \{show b} \{show d})"
    show (Cons     _ a b)      = "(cons \{show a} \{show b})"
    show (Car      _ e)        = "(car \{show e})"
    show (Cdr      _ e)        = "(cdr \{show e})"
    show (Let      _ b r body) = "(let \{show b} \{show r} \{show body})"
    show (Ann      _ q e ty)   = "(: \{show e} \{show ty} \{show q})"
    show (TyCon    _ n)        = show n
    show (DataCon  _ n)        = show n
    show (Case     _ s alts)   = "(case \{show s}\{concatMap (\a => " \{show a}") alts})"
    show (EqTy     _ ty a b)   = "(≡ \{show ty} \{show a} \{show b})"
    show (Refl     _)          = "refl"
    show (Subst    _ m p v)    = "(subst \{show m} \{show p} \{show v})"
    show (LamCase  _ arms)     =
      "(fn" ++ concatMap (\(p, e) => " [\{show p} \{show e}]") arms ++ ")"
    show (Hole      _ Nothing)  = "?"
    show (Hole      _ (Just n)) = "?\{show n}"
    show (ELazy     _ e)        = "(lazy \{show e})"
    show (EForce    _ e)        = "(force \{show e})"
    show (Inductive _ cs)       =
      "(induction\{concatMap (\(n, ty) => " [\{show n} \{show ty}]") cs})"

