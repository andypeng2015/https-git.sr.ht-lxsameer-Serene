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
module Tests.Semantic

import Tests.Core
import Data.List1

import Serene.Core
import Serene.Reader
import Serene.HighLevel.Expression
import Serene.HighLevel.Semantic

%default covering

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------

||| Parse source, convert the first form via toExpr, and compare show output.
convertAs : String -> String -> IO Bool
convertAs src expected =
  case runResult (read "test" src) of
    Left errs => do
      report $ putStrLn "\tparse failed: \{showErrors errs}"
      pure False
    Right [stx] =>
      case runResult (toExpr stx) of
        Left errs => do
          report $ putStrLn "\ttoExpr failed: \{showErrors errs}"
          pure False
        Right expr =>
          if show expr == expected
            then pure True
            else do
              report $ do
                putStrLn "\texpected: \{expected}"
                putStrLn "\tactual:   \{show expr}"
              pure False
    Right xs => do
      report $ putStrLn "\texpected one form, got \{show (length xs)}"
      pure False


||| Parse source, expect toExpr to fail.
failsToConvert : String -> IO Bool
failsToConvert src =
  case runResult (read "test" src) of
    Left _ => do
      report $ putStrLn "\tparse itself failed (expected toExpr failure)"
      pure False
    Right [stx] =>
      case runResult (toExpr stx) of
        Left _ => pure True
        Right expr => do
          report $ putStrLn "\texpected failure, got: \{show expr}"
          pure False
    Right _ => do
      report $ putStrLn "\texpected one form"
      pure False

--------------------------------------------------------------------------------
-- Tests
--------------------------------------------------------------------------------

semanticTests : List Test
semanticTests =
  -- Atoms
  [ test "symbol" $
      convertAs "foo" "foo"

  , test "integer literal" $
      convertAs "42" "42"

  , test "string literal" $
      convertAs "\"hello\"" "\"hello\""

  , test "float literal" $
      convertAs "3.14" "3.14"

  , test "refl" $
      convertAs "refl" "refl"

  -- Note: ?x holes require reader support (? is currently illegal symbol start)
  -- so we test toExpr directly with a constructed SSymbol
  , test "hole via constructed syntax" $
      case runResult (toExpr (SSymbol absurdMetadata "?x")) of
        Right expr => pure (show expr == "?x")
        Left _ => pure False

  , test "keyword" $
      convertAs ":foo" ":foo"

  -- Annotated symbols
  , test "annotated symbol (: x Nat)" $
      convertAs "(: x Nat)" "(: x Nat)"

  , test "annotated symbol with quantity (: x Nat 1)" $
      convertAs "(: x Nat 1)" "(: x Nat 1)"

  , test "annotated symbol with zero quantity" $
      convertAs "(: x Nat 0)" "(: x Nat 0)"

  -- Lambda
  , test "lambda with one param" $
      convertAs "(λ [x] x)" "(λ [x] x)"

  , test "lambda with fn alias" $
      convertAs "(fn [x] x)" "(λ [x] x)"

  , test "lambda with multiple params" $
      convertAs "(λ [x y] x)" "(λ [x y] x)"

  , test "lambda with annotated param" $
      convertAs "(λ [(: x Nat)] x)" "(λ [(: x Nat)] x)"

  , test "lambda malformed fails" $
      failsToConvert "(λ x)"

  -- Pi / forall
  , test "pi type" $
      convertAs "(∀ [(: x Nat)] Nat)" "(∀ [(: x Nat)] Nat)"

  -- Sigma / exists
  , test "sigma type" $
      convertAs "(∃ [(: x Nat)] Nat)" "(∃ [(: x Nat)] Nat)"

  -- Arrow
  , test "arrow desugars to pi" $
      convertAs "(-> Nat Nat)" "(∀ [(: _ Nat)] Nat)"

  , test "arrow with three args" $
      convertAs "(-> Nat Bool Nat)" "(∀ [(: _ Nat)] (∀ [(: _ Bool)] Nat))"

  , test "arrow with no args fails" $
      failsToConvert "(->)"

  -- Def
  , test "def with bare name" $
      convertAs "(def x 42)" "(def x 42)"

  , test "def with annotated name" $
      convertAs "(def (: x Nat) 42)" "(def (: x Nat) 42)"

  , test "def malformed fails" $
      failsToConvert "(def)"

  -- DefType
  , test "deftype with constructors" $
      convertAs "(deftype Bool (: True Bool) (: False Bool))"
                "(deftype Bool  (: (: True Bool) Bool) (: (: False Bool) Bool))"

  , test "deftype with params and constructors" $
      convertAs "(deftype (: List (-> (U 0) (U 0))) a (: Nil (List a)) (: Cons (-> a (-> (List a) (List a)))))"
                "(deftype (: List (∀ [(: _ (U 0))] (U 0))) a (: (: Nil (List a)) (List a)) (: (: Cons (∀ [(: _ a)] (∀ [(: _ (List a))] (List a)))) (∀ [(: _ a)] (∀ [(: _ (List a))] (List a)))))"

  -- Application
  , test "simple application" $
      convertAs "(f x)" "(f x)"

  , test "multi-arg application" $
      convertAs "(f x y z)" "(((f x) y) z)"

  , test "nested application" $
      convertAs "(f (g x))" "(f (g x))"

  -- Empty list
  , test "empty list fails" $
      failsToConvert "()"

  -- Seq
  , test "seq in expression position" $
      convertAs "[1 2 3]" "[1 2 3]"

  -- Quote forms
  , test "quote" $
      convertAs "'foo" "'foo"

  -- Wildcard pattern in lambda
  , test "lambda with wildcard" $
      convertAs "(λ [_] 42)" "(λ [_] 42)"

  -- &rest pattern in lambda
  , test "lambda with &rest" $
      convertAs "(λ [x (&rest xs)] x)" "(λ [x &rest xs] x)"
  ]


public export
tests : IO Bool
tests = suite "Serene.HighLevel.Semantic" semanticTests
