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
module Tests.Core

import System

--------------------------------------------------------------------------------
--- Test type
--------------------------------------------------------------------------------

||| A named test case. `run` returns True on success, False on failure.
public export
record Test where
  constructor MkTest
  name : String
  run  : IO Bool


||| Smart constructor for a test case.
public export
test : String -> IO Bool -> Test
test = MkTest


--------------------------------------------------------------------------------
-- Assertions
--------------------------------------------------------------------------------
public export
reportStart : IO ()
reportStart = do
      putStr "---\n"

public export
reportEnd : IO ()
reportEnd = do
      putStrLn "  ------ Failed."

public export
report : IO () -> IO ()
report action = do
      reportStart
      action
      reportEnd

||| Print the comparison failure message
public export
putFailedComp : Show a => a -> a -> IO ()
putFailedComp expected actual = report $ do
      putStrLn "\texpected: \{show expected}"
      putStrLn "\tactual:   \{show actual}"

||| Assert two values are equal, printing a diff on failure.
public export
assertEqual : (Show a, Eq a) => a -> a -> IO Bool
assertEqual expected actual =
  if expected == actual
    then pure True
    else do
      putFailedComp expected actual
      pure False

||| Assert that a Bool is True.
public export
assertTrue : Bool -> IO Bool
assertTrue = pure

||| Assert that a Bool is False.
public export
assertFalse : Bool -> IO Bool
assertFalse = pure . not

||| Assert the result is Right, ignoring the inner value.
public export
assertRight : Show e => Either e a -> IO Bool
assertRight (Right _) = pure True
assertRight (Left e)  = do
  report $ putStrLn $ "\texpected Right, got Left: \{show e}"
  pure False

||| Assert the result is Left, ignoring the inner value.
public export
assertLeft : Show a => Either e a -> IO Bool
assertLeft (Left _)  = pure True
assertLeft (Right a) = do
  report $ putStrLn "\texpected Left, got Right: \{show a}"
  pure False

--------------------------------------------------------------------------------
-- Runner
--------------------------------------------------------------------------------

runOne : Test -> IO Bool
runOne t = do
  putStr $ "  \{t.name}\t"
  result <- t.run
  putStr $ if result then "ok\n" else ""
  pure result

||| Run a named group of tests, returning True if all pass.
public export
suite : String -> List Test -> IO Bool
suite groupName tests = do
  putStrLn groupName
  results <- traverse runOne tests
  pure $ all id results

||| Run all suites, print a summary, and exit with a non-zero code on failure.
public export
testMain : List (IO Bool) -> IO ()
testMain suites = do
  results <- traverse id suites
  putStrLn (summary results)
  if all id results then exitSuccess else exitWith (ExitFailure 1)
  where
    summary : List Bool -> String
    summary rs =
      "\n\{show (length (filter id rs))}/\{show (length rs)} suites passed."
