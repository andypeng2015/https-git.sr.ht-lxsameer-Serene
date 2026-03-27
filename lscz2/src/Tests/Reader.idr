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
module Tests.Reader

import Tests.Core
import Serene.Core
import Serene.Reader
import Data.List1

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------

||| Parse src and compare the rendered output to `expected`.
||| Uses `show` for comparison since Syntax has no Eq instance.
parsesAs : String -> List Syntax -> IO Bool
parsesAs src expected =
  case readSrc src of
    Left  errs   => do
      report $ do
        putStrLn "\tparse failed: \{showErrors errs}"
      pure False
    Right actual =>
      if show actual == show expected
        then pure True
        else do
          putFailedComp expected actual
          pure False
||| Parse src and assert the result is Left (i.e., a parse error).
failsToParse : String -> IO Bool
failsToParse src =
  case readSrc src of
    Left  _  => pure True
    Right ok => do
      report $ putStrLn  "\texpected parse error, got: \{show ok}"
      pure False

--------------------------------------------------------------------------------
-- Tests
--------------------------------------------------------------------------------

readerTests : List Test
readerTests =
  [ test "empty input parses to no forms" $
      parsesAs "" []

  , test "whitespace-only parses to no forms" $
      parsesAs "   \n\t  " []

  , test "line comment is ignored" $
      parsesAs "; this is a comment\n" []

  , test "inline comment following a form is ignored" $
      parsesAs "foo ; comment" [SSymbol "foo"]

  , test "simple symbol" $
      parsesAs "foo" [SSymbol "foo"]

  , test "symbol with hyphens" $
      parsesAs "my-func" [SSymbol "my-func"]

  , test "positive integer" $
      parsesAs "42" [SNumber (I64 42)]

  , test "negative integer" $
      parsesAs "-7" [SNumber (I64 (-7))]

  , test "positive float" $
      parsesAs "3.14" [SFloat 3.14]

  , test "negative float" $
      parsesAs "-0.5" [SFloat (-0.5)]

  , test "string literal" $
      parsesAs "\"hello\"" [SString "hello"]

  , test "string with escape sequences" $
      parsesAs "\"a\\nb\"" [SString "a\nb"]

  , test "empty list" $
      parsesAs "()" [SList []]

  , test "list with one element" $
      parsesAs "(foo)" [SList [SSymbol "foo"]]

  , test "list with multiple elements" $
      parsesAs "(foo 1 2)" [SList [SSymbol "foo", SNumber (I64 1), SNumber (I64 2)]]

  , test "nested list" $
      parsesAs "((a b) (c d))"
        [SList [SList [SSymbol "a", SSymbol "b"],
                SList [SSymbol "c", SSymbol "d"]]]

  , test "quoted symbol" $
      parsesAs "'foo" [SQuote (SSymbol "foo")]

  , test "quoted list" $
      parsesAs "'(a b)" [SQuote (SList [SSymbol "a", SSymbol "b"])]

  , test "multiple top-level forms" $
      parsesAs "foo bar baz"
        [SSymbol "foo", SSymbol "bar", SSymbol "baz"]

  , test "mixed top-level forms" $
      parsesAs "42 \"hello\" (+ 1 2)"
        [SNumber (I64 42), SString "hello",
         SList [SSymbol "+", SNumber (I64 1), SNumber (I64 2)]]

  , test "unmatched open paren fails" $
      failsToParse "("

  , test "unmatched close paren fails" $
      failsToParse ")"

  , test "unterminated string fails" $
      failsToParse "\"unterminated"
  ]

-------------------------------------------------------------------------------
-- Suite entry point
-------------------------------------------------------------------------------
||| The reader test suite.
public export
tests : IO Bool
tests = suite "Serene.Reader" readerTests
