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
  case runResult (read "test" src) of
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
  case runResult (read "test" src) of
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
      parsesAs "foo ; comment" [SSymbol absurdMetadata "foo"]

  , test "simple symbol" $
      parsesAs "foo" [SSymbol absurdMetadata "foo"]

  , test "symbol with hyphens" $
      parsesAs "my-func" [SSymbol absurdMetadata "my-func"]

  , test "positive integer" $
      parsesAs "42" [SNumber absurdMetadata (I64 42)]

  , test "negative integer" $
      parsesAs "-7" [SNumber absurdMetadata (I64 (-7))]

  , test "positive float" $
      parsesAs "3.14" [SFloat absurdMetadata 3.14]

  , test "negative float" $
      parsesAs "-0.5" [SFloat absurdMetadata (-0.5)]

  , test "string literal" $
      parsesAs "\"hello\"" [SString absurdMetadata "hello"]

  , test "string with escape sequences" $
      parsesAs "\"a\\nb\"" [SString absurdMetadata "a\nb"]

  , test "empty list" $
      parsesAs "()" [SList absurdMetadata []]

  , test "list with one element" $
      parsesAs "(foo)" [SList absurdMetadata [SSymbol absurdMetadata "foo"]]

  , test "list with multiple elements" $
      parsesAs "(foo 1 2)"
        [SList absurdMetadata
          [SSymbol absurdMetadata "foo",
           SNumber absurdMetadata (I64 1),
           SNumber absurdMetadata (I64 2)]]

  , test "nested list" $
      parsesAs "((a b) (c d))"
        [SList absurdMetadata
          [SList absurdMetadata [SSymbol absurdMetadata "a", SSymbol absurdMetadata "b"],
           SList absurdMetadata [SSymbol absurdMetadata "c", SSymbol absurdMetadata "d"]]]

  , test "empty seq" $
      parsesAs "[]" [SSeq absurdMetadata []]

  , test "seq with one element" $
      parsesAs "[foo]" [SSeq absurdMetadata [SSymbol absurdMetadata "foo"]]

  , test "seq with multiple elements" $
      parsesAs "[foo 1 2]"
        [SSeq absurdMetadata
          [SSymbol absurdMetadata "foo",
           SNumber absurdMetadata (I64 1),
           SNumber absurdMetadata (I64 2)]]

  , test "nested Seq" $
      parsesAs "[[a b] (c d)]"
        [SSeq absurdMetadata
          [SSeq  absurdMetadata [SSymbol absurdMetadata "a", SSymbol absurdMetadata "b"],
           SList absurdMetadata [SSymbol absurdMetadata "c", SSymbol absurdMetadata "d"]]]

  , test "quoted symbol" $
      parsesAs "'foo" [SQuote absurdMetadata (SSymbol absurdMetadata "foo")]

  , test "quoted list" $
      parsesAs "'(a b)"
        [SQuote absurdMetadata
          (SList absurdMetadata [SSymbol absurdMetadata "a", SSymbol absurdMetadata "b"])]

  , test "quasiquoted symbol" $
      parsesAs "`foo" [SQuasiquote absurdMetadata (SSymbol absurdMetadata "foo")]

  , test "quasiquoted list with unquote" $
      parsesAs "`(a ,b)"
        [SQuasiquote absurdMetadata
          (SList absurdMetadata
            [SSymbol absurdMetadata "a",
             SUnquote absurdMetadata (SSymbol absurdMetadata "b")])]

  , test "unquote-splice" $
      parsesAs "`(a ,@xs)"
        [SQuasiquote absurdMetadata
          (SList absurdMetadata
            [SSymbol absurdMetadata "a",
             SUnquoteSplice absurdMetadata (SSymbol absurdMetadata "xs")])]

  , test "multiple top-level forms" $
      parsesAs "foo bar baz"
        [SSymbol absurdMetadata "foo",
         SSymbol absurdMetadata "bar",
         SSymbol absurdMetadata "baz"]

  , test "mixed top-level forms" $
      parsesAs "42 \"hello\" (+ 1 2)"
        [SNumber absurdMetadata (I64 42),
         SString absurdMetadata "hello",
         SList absurdMetadata
           [SSymbol absurdMetadata "+",
            SNumber absurdMetadata (I64 1),
            SNumber absurdMetadata (I64 2)]]

  , test "unmatched open paren fails" $
      failsToParse "("

  , test "unmatched close paren fails" $
      failsToParse ")"

  , test "unterminated string fails" $
      failsToParse "\"unterminated"
  ]

-------------------------------------------------------------------------------
-- Metadata helpers
-------------------------------------------------------------------------------

||| Parse with `read`, returning the metadata of the first form.
firstMeta : String -> String -> IO (Maybe Metadata)
firstMeta ns src =
  case runResult (read ns src) of
    Left  _        => pure Nothing
    Right []       => pure Nothing
    Right (x :: _) => pure (Just (metadata x))

||| Assert the first form's location equals `expected`.
checkLoc : String -> Location -> IO Bool
checkLoc src expected = do
  mm <- firstMeta "test" src
  case mm of
    Nothing => do
      report $ putStrLn "\tno form parsed or parse error"
      pure False
    Just m  => assertEqual expected m.loc

-------------------------------------------------------------------------------
-- Metadata tests
-------------------------------------------------------------------------------

metadataTests : List Test
metadataTests =
  [ test "namespace comes from the argument passed to read" $
      case runResult (read "serene.core" "foo") of
        Left  _        => pure False
        Right []       => pure False
        Right (x :: _) => assertEqual "serene.core" (metadata x).namespace_

  , test "symbol at start of input is at 1:1, length 3" $
      checkLoc "foo" (At 1 1 3)

  , test "symbol after leading whitespace has correct column" $
      checkLoc "  foo" (At 1 3 3)

  , test "symbol after a newline is on line 2" $
      checkLoc "\nfoo" (At 2 1 3)

  , test "list metadata is at the opening paren, spans full list" $
      checkLoc "(foo)" (At 1 1 5)

  , test "string metadata is at the opening quote, includes both quotes" $
      checkLoc "\"hello\"" (At 1 1 7)

  , test "integer metadata starts at first digit, spans full literal" $
      checkLoc "42" (At 1 1 2)

  , test "negative number metadata starts at the sign" $
      checkLoc "-7" (At 1 1 2)
  ]

-------------------------------------------------------------------------------
-- Suite entry points
-------------------------------------------------------------------------------

||| The reader parsing suite.
public export
tests : IO Bool
tests = suite "Serene.Reader" readerTests

||| The reader metadata suite.
public export
metaTests : IO Bool
metaTests = suite "Serene.Reader/metadata" metadataTests
