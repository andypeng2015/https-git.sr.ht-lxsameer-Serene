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
module Tests.HighLevel

import Tests.Core
import Serene.Core
import Serene.Core.Errors
import Serene.Core.Result
import Serene.Pipeline
import Serene.Reader
import Serene.HighLevel.Expr
import Serene.HighLevel.Env
import Serene.HighLevel.Passes
import Serene.HighLevel.MacroExpand
import Serene.HighLevel.ScopeCheck
import Data.List1

-------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------

||| Parse `src` and lower the single top-level form to an `Expr`.
lowerExpr : String -> Result Expr
lowerExpr src = do
  forms <- read "test" src
  case forms of
    [s] => lowerExprPass.runPass s
    _   => failure absurdMetadata Absurd "expected exactly one form"

||| Parse `src` and lower all top-level forms to `Decl`s.
lowerProgram : String -> Result (List Decl)
lowerProgram src = do
  forms <- read "test" src
  lowerProgramPass.runPass forms

||| Parse + lower + scope-check `src` starting from `initEnv`.
scopeCheck : String -> Env -> Result (Env, List Decl)
scopeCheck src initEnv = do
  forms <- read "test" src
  decls <- lowerProgramPass.runPass forms
  scopeCheckProgram initEnv decls

||| Assert a `Result` succeeds and its `show` equals `expected`.
showsAs : Show a => Result a -> String -> IO Bool
showsAs r expected =
  case runResult r of
    Left errs =>
      report (putStrLn "\tunexpected failure: \{showErrors errs}") *> pure False
    Right x   =>
      if show x == expected
        then pure True
        else do
          report $ do
            putStrLn "\texpected: \{expected}"
            putStrLn "\tactual:   \{show x}"
          pure False

||| Assert a `Result` fails with the given error type (checked against the
||| first error in the list).
failsWith : Result a -> ErrorType -> IO Bool
failsWith r expected =
  case runResult r of
    Right _ =>
      report (putStrLn "\texpected error \{show expected}, got success") *> pure False
    Left ((MkError _ et _) ::: _) =>
      assertEqual expected et

-------------------------------------------------------------------------------
-- Expression lowering tests
-------------------------------------------------------------------------------

exprLowerTests : List Test
exprLowerTests =
  [ test "integer literal" $
      showsAs (lowerExpr "42") "42"

  , test "float literal" $
      showsAs (lowerExpr "3.14") "3.14"

  , test "string literal" $
      showsAs (lowerExpr "\"hello\"") "\"hello\""

  , test "bare symbol becomes Atom" $
      showsAs (lowerExpr "foo") "foo"

  , test "Type becomes Universe 0" $
      showsAs (lowerExpr "Type") "Type"

  , test "(Type 0) becomes Universe 0" $
      showsAs (lowerExpr "(Type 0)") "Type"

  , test "(Type 1) becomes Universe 1" $
      showsAs (lowerExpr "(Type 1)") "(Type (S 0))"

  , test "refl becomes Refl" $
      showsAs (lowerExpr "refl") "refl"

  -- NOTE: ? and ?x are not yet supported by the Reader (?  is an illegal
  -- symbol-start character).  Hole lowering exists in Passes.idr but requires
  -- a Reader extension to produce SSymbol "?" / "?name".

  , test "(-> A B) becomes non-dependent Pi" $
      showsAs (lowerExpr "(-> A B)") "(Π (: _ A ω) B)"

  , test "(-> A B C) is right-associative" $
      showsAs (lowerExpr "(-> A B C)") "(Π (: _ A ω) (Π (: _ B ω) C))"

  , test "(Π (: x A) B) becomes dependent Pi" $
      showsAs (lowerExpr "(Π (: x A) B)") "(Π (: x A ω) B)"

  , test "(Π (: x A 0) B) preserves erased quantity" $
      showsAs (lowerExpr "(Π (: x A 0) B)") "(Π (: x A 0) B)"

  , test "(fn (: x A) x) becomes Lam with explicit binder" $
      showsAs (lowerExpr "(fn (: x A) x)") "(fn (: x A ω) x)"

  , test "(fn [(: x A) (: y B)] x) curries to nested Lam" $
      showsAs (lowerExpr "(fn [(: x A) (: y B)] x)")
        "(fn (: x A ω) (fn (: y B ω) x))"

  , test "(Π [Type Nat] Type) bare symbols become anonymous typed binders" $
      showsAs (lowerExpr "(Π [Type Nat] Type)") "(Π (: _ Type ω) (Π (: _ Nat ω) Type))"

  , test "(Π Nat Type) single bare symbol becomes anonymous typed binder" $
      showsAs (lowerExpr "(Π Nat Type)") "(Π (: _ Nat ω) Type)"

  , test "(Σ (: x A) B) becomes Sigma" $
      showsAs (lowerExpr "(Σ (: x A) B)") "(Σ (: x A ω) B)"

  , test "(Σ Nat Type) bare symbol in Σ becomes anonymous typed binder" $
      showsAs (lowerExpr "(Σ Nat Type)") "(Σ (: _ Nat ω) Type)"

  , test "(cons a b) becomes Cons" $
      showsAs (lowerExpr "(cons a b)") "(cons a b)"

  , test "(car p) becomes Car" $
      showsAs (lowerExpr "(car p)") "(car p)"

  , test "(cdr p) becomes Cdr" $
      showsAs (lowerExpr "(cdr p)") "(cdr p)"

  , test "(: e T) becomes Ann with Many quantity" $
      showsAs (lowerExpr "(: foo Bar)") "(: foo Bar ω)"

  , test "(: e T 0) becomes Ann with Zero quantity" $
      showsAs (lowerExpr "(: foo Bar 0)") "(: foo Bar 0)"

  , test "(: e T 1) becomes Ann with One quantity" $
      showsAs (lowerExpr "(: foo Bar 1)") "(: foo Bar 1)"

  , test "(let [(: x Nat) 42] x) becomes Let" $
      showsAs (lowerExpr "(let [(: x Nat) 42] x)") "(let (: x Nat ω) 42 x)"

  , test "(case n [_ y]) becomes Case with wildcard arm" $
      showsAs (lowerExpr "(case n [_ y])") "(case n [_ y])"

  , test "(case n [x (f x)]) becomes Case with variable arm" $
      showsAs (lowerExpr "(case n [x (f x)])") "(case n [x (f x)])"

  , test "(case n ...) with multiple arms" $
      showsAs (lowerExpr "(case n [Z n] [S m])")
        "(case n [Z n] [S m])"

  , test "(≡ Nat a b) becomes EqTy" $
      showsAs (lowerExpr "(≡ Nat a b)") "(≡ Nat a b)"

  , test "(subst mot prf v) becomes Subst" $
      showsAs (lowerExpr "(subst mot prf v)") "(subst mot prf v)"

  , test "(f x) becomes App" $
      showsAs (lowerExpr "(f x)") "(f x)"

  , test "(f x y) left-folds to nested App" $
      showsAs (lowerExpr "(f x y)") "((f x) y)"

  , test "() is a lowering error" $
      failsWith (lowerExpr "()") MalformedSpecialForm

  , test "(foo) is a lowering error — zero-argument calls don't exist" $
      failsWith (lowerExpr "(foo)") MalformedSpecialForm

  , test "[] in expression position is a lowering error" $
      failsWith (lowerExpr "[]") NotImplemented

  , test "malformed induction constructor is a lowering error" $
      failsWith (lowerExpr "(induction (bad form))") MalformedSpecialForm

  -- Reader synonyms
  , test "λ is a synonym for fn" $
      showsAs (lowerExpr "(λ (: x A) x)") "(fn (: x A ω) x)"

  , test "∀ is a synonym for Π" $
      showsAs (lowerExpr "(∀ (: x A) B)") "(Π (: x A ω) B)"

  , test "∃ is a synonym for Σ" $
      showsAs (lowerExpr "(∃ (: x A) B)") "(Σ (: x A ω) B)"

  -- `the` synonym
  , test "(the Nat x) becomes Ann with Many quantity" $
      showsAs (lowerExpr "(the Nat x)") "(: x Nat ω)"

  , test "(the Nat x 0) becomes Ann with Zero quantity" $
      showsAs (lowerExpr "(the Nat x 0)") "(: x Nat 0)"

  , test "(the Nat x 1) becomes Ann with One quantity" $
      showsAs (lowerExpr "(the Nat x 1)") "(: x Nat 1)"

  -- Keyword literals
  , test ":foo becomes keyword literal" $
      showsAs (lowerExpr ":foo") ":foo"

  , test ":bar-baz keyword with hyphen" $
      showsAs (lowerExpr ":bar-baz") ":bar-baz"

  -- lazy / force
  , test "(lazy x) becomes ELazy" $
      showsAs (lowerExpr "(lazy x)") "(lazy x)"

  , test "(force x) becomes EForce" $
      showsAs (lowerExpr "(force x)") "(force x)"

  , test "(force (lazy x)) nested" $
      showsAs (lowerExpr "(force (lazy x))") "(force (lazy x))"
  ]

-------------------------------------------------------------------------------
-- Program lowering tests
-------------------------------------------------------------------------------

programLowerTests : List Test
programLowerTests =
  [ test "(def (: x Nat) 42) lowers to DDef" $
      showsAs (lowerProgram "(def (: x Nat) 42)") "[(def (: x Nat ω) 42)]"

  , test "(def (: Bool Type) (induction ...)) lowers to DDefType" $
      showsAs (lowerProgram "(def (: Bool Type) (induction True False))")
        "[(def (: Bool Type) (induction [True Self] [False Self]))]"

  , test "induction with no constructors is allowed (uninhabited type)" $
      showsAs (lowerProgram "(def (: Void Type) (induction))")
        "[(def (: Void Type) (induction))]"

  , test "induction with explicit ctor types uses [Name ty] form" $
      showsAs (lowerProgram "(def (: Nat Type) (induction Zero [Succ (-> Self Self)]))")
        "[(def (: Nat Type) (induction [Zero Self] [Succ (Π (: _ Self ω) Self)]))]"

  , test "induction in expression position is first-class (parameterised via fn)" $
      showsAs (lowerProgram "(def (: Maybe (Π (: A Type) Type)) (fn (: A Type) (induction Nothing [Just (-> A (Maybe A))])))")
        "[(def (: Maybe (Π (: A Type ω) Type) ω) (fn (: A Type ω) (induction [Nothing Self] [Just (Π (: _ A ω) (Maybe A))])))]"

  , test "multiple top-level defs produce a list" $
      showsAs (lowerProgram "(def (: x Nat) 1)\n(def (: y Nat) 2)")
        "[(def (: x Nat ω) 1), (def (: y Nat ω) 2)]"

  , test "bare symbol at top level is a lowering error" $
      failsWith (lowerProgram "foo") MalformedSpecialForm

  , test "(def) with wrong arg count is a lowering error" $
      failsWith (lowerProgram "(def)") MalformedSpecialForm

  , test "(def (: x Nat)) without body is a lowering error" $
      failsWith (lowerProgram "(def (: x Nat))") MalformedSpecialForm

  , test "expression list at top level is a lowering error" $
      failsWith (lowerProgram "(+ 1 2)") MalformedSpecialForm

  , test "(def x 42) with bare name lowers to DDef with inferred type" $
      showsAs (lowerProgram "(def x 42)") "[(def (: x ? ω) 42)]"

  , test "(def (the Nat x) 42) with the-binder lowers to DDef" $
      showsAs (lowerProgram "(def (the Nat x) 42)") "[(def (: x Nat ω) 42)]"
  ]

-------------------------------------------------------------------------------
-- Scope check tests
-------------------------------------------------------------------------------

-- A program that defines a type A and a function over it.
-- Used to build the test env.
progWithA : String
progWithA = "(def (: A Type) (induction))\n(def (: f (-> A A)) (fn (: x A) x))"

scopeCheckTests : List Test
scopeCheckTests =
  [ test "unbound variable in type position fails with UnboundVariable" $
      -- Foo is not in env
      failsWith (map snd (scopeCheck "(def (: x Foo) 42)" emptyEnv))
        UnboundVariable

  , test "unbound variable in body position fails with UnboundVariable" $
      failsWith (map snd (scopeCheck "(def (: x Nat) unknownVar)" emptyEnv))
        UnboundVariable

  , test "well-scoped program succeeds" $
      case runResult (scopeCheck progWithA emptyEnv) of
        Left errs => report (putStrLn "\tunexpected failure: \{showErrors errs}") *> pure False
        Right _   => pure True

  , test "binder gets unique index — visible as name$n in show" $
      -- After scope-checking (fn (: x A) x) with A in env:
      -- The Pi type binder _ gets $0, then x gets $1
      showsAs (map snd (scopeCheck progWithA emptyEnv))
        "[(def (: A Type) (induction)), (def (: f (Π (: _$0 A ω) A) ω) (fn (: x$1 A ω) x$1))]"

  , test "inner binding shadows outer — both get distinct unique indices" $
      -- (fn (: x A) (fn (: x A) x)) — inner x shadows outer x
      -- outer x → $1 (after _ in Pi gets $0), inner x → $3 (after another _ gets $2)
      showsAs (map snd (scopeCheck
          "(def (: A Type) (induction))\n(def (: f (-> A (-> A A))) (fn (: x A) (fn (: x A) x)))"
          emptyEnv))
        "[(def (: A Type) (induction)), (def (: f (Π (: _$0 A ω) (Π (: _$1 A ω) A)) ω) (fn (: x$2 A ω) (fn (: x$3 A ω) x$3)))]"

  , test "type constructors and data constructors in same program" $
      showsAs (map snd (scopeCheck
          "(def (: Bool Type) (induction True False))\n(def (: b Bool) True)"
          emptyEnv))
        "[(def (: Bool Type) (induction [True Bool] [False Bool])), (def (: b Bool ω) True)]"

  , test "def name is available to subsequent defs" $
      -- x defined first, then y references x
      case runResult (scopeCheck
          "(def (: Nat Type) (induction Zero [Succ (-> Self Self)]))\n(def (: x Nat) Zero)\n(def (: y Nat) x)"
          emptyEnv) of
        Left errs => report (putStrLn "\tunexpected failure: \{showErrors errs}") *> pure False
        Right _   => pure True
  ]

-------------------------------------------------------------------------------
-- Macro expansion tests
-------------------------------------------------------------------------------

||| Parse, macro-expand with `builtinEnv`, then lower to `Decl`s.
expandProgram : String -> Result (List Decl)
expandProgram src = do
  forms  <- read "test" src
  forms' <- (macroExpandPass builtinEnv).runPass forms
  lowerProgramPass.runPass forms'

macroExpandTests : List Test
macroExpandTests =
  [ test "defn expands to def + fn (single binder)" $
      showsAs (expandProgram "(defn (: f (-> Nat Nat)) [x] x)")
        "[(def (: f (Π (: _ Nat ω) Nat) ω) (fn (: x ? ω) x))]"

  , test "defn multi-clause expands to def + fn with multiple clauses" $
      showsAs (expandProgram "(defn (: f (-> Nat Nat)) [Z] Z [x] x)")
        "[(def (: f (Π (: _ Nat ω) Nat) ω) (fn [Z Z] [x x]))]"

  , test "defn missing clause is a macro error" $
      failsWith (expandProgram "(defn (: f Nat))") MalformedSpecialForm

  , test "non-macro top-level forms pass through unchanged" $
      showsAs (expandProgram "(def (: x Nat) 42)")
        "[(def (: x Nat ω) 42)]"
  ]

-------------------------------------------------------------------------------
-- Suite entry points
-------------------------------------------------------------------------------

public export
exprTests : IO Bool
exprTests = suite "Serene.HighLevel.Passes/expressions" exprLowerTests

public export
programTests : IO Bool
programTests = suite "Serene.HighLevel.Passes/program" programLowerTests

public export
scopeTests : IO Bool
scopeTests = suite "Serene.HighLevel.ScopeCheck" scopeCheckTests

public export
macroTests : IO Bool
macroTests = suite "Serene.HighLevel.MacroExpand" macroExpandTests
