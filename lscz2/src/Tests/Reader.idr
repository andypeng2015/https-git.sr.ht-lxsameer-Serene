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
      putStrLn ""
      putStrLn $ "    parse failed: \{showErrors errs}"
      pure False
    Right actual =>
      if show actual == show expected
        then pure True
        else do
          putStrLn ""
          putStrLn $ "    expected: \{show expected}"
          putStrLn $ "    actual:   \{show actual}"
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

  ]

-------------------------------------------------------------------------------
-- Suite entry point
-------------------------------------------------------------------------------
||| The reader test suite.
public export
tests : IO Bool
tests = suite "Serene.Reader" readerTests
