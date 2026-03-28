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
module Tests.Pipeline

import Tests.Core
import Serene.Core
import Serene.Pipeline
import Data.IORef
import Data.List1

%hide Prelude.Ops.infixl.(|>)

passA : Pass Int String
passA = makePass show

passB : Pass String String
passB = makePass (++ "!!")

passC : PassT String IO String
passC = MkPass ok

--------------------------------------------------------------------------------
-- Passes that form a String -> String pipeline
-- with Nat and (Nat, Nat) as the intermediate types.
--
-- This tests that |> can safely thread values through richer intermediate
-- representations while the overall pipeline type stays String -> String.
--------------------------------------------------------------------------------

||| Stage 1: measure string length, yielding a Nat.
charCount : Pass String Nat
charCount = makePass length

||| Stage 2: expand a count into a (count, doubled) pair.
doubleCount : Pass Nat (Nat, Nat)
doubleCount = makePass (\n => (n, n * 2))

||| Stage 3: render the pair as "a/b".
formatRatio : Pass (Nat, Nat) String
formatRatio = makePass (\(a, b) => show a ++ "/" ++ show b)

||| The assembled String -> String pipeline. Despite being typed as
||| Pass String String, it internally routes through Nat and (Nat, Nat).
stringPipeline : Pass String String
stringPipeline = charCount |> doubleCount |> formatRatio

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------

||| Run a pure pass and check that it succeeds with the expected value.
runOk : (Show a, Eq a) => a -> Pass b a -> b -> IO Bool
runOk expected p input =
  case runResult (p.runPass input) of
    Right actual => assertEqual expected actual
    Left errs    => do
      report $ putStrLn "\tpass failed: \{showErrors errs}"
      pure False

||| Run a pure pass and check that it fails.
runFails : Pass b a -> b -> IO Bool
runFails p input =
  case runResult (p.runPass input) of
    Left _  => pure True
    Right _ => do
      report $ putStrLn "\texpected failure, but pass succeeded"
      pure False

--------------------------------------------------------------------------------
-- Tests
--------------------------------------------------------------------------------

pipelineTests : List Test
pipelineTests =
  [ test "makePass wraps a total function without failure" $
      runOk "42" (makePass show) 42

  , test "runPass executes a basic pass" $
      runOk "4" passA 4

  , test "|> composes two passes with the same monad" $
      runOk "4!!" (passA |> passB) 4

  , test "|> associates left across three passes" $
      let appendDot : Pass String String
          appendDot = makePass (++ ".")
      in runOk "4!!." (passA |> passB |> appendDot) 4

  , test "failure in the first pass short-circuits the pipeline" $
      let failPass : Pass Int String
          failPass = MkPass $ \_ => failure absurdMetadata Absurd "deliberate"
      in runFails (failPass |> passB) 42

  , test "failure in a middle pass short-circuits the pipeline" $
      let failB : Pass String String
          failB = MkPass $ \_ => failure absurdMetadata Absurd "deliberate"
      in runFails (passA |> failB) 42

  -- |=> cross-monad composition
  , test "|=> lifts a pure pass into an IO context" $ do
      result <- runResultIO ((passA |=> passC).runPass 4)
      case result of
        Right v => assertEqual "4" v
        Left e  => do
          report $ putStrLn "\tunexpected failure: \{showErrors e}"
          pure False

  , test "|=> composes a |> chain with an effectful pass" $ do
      result <- runResultIO ((passA |> passB |=> passC).runPass 4)
      case result of
        Right v => assertEqual "4!!" v
        Left e  => do
          report $ putStrLn "\tunexpected failure: \{showErrors e}"
          pure False

  -- tapPass
  , test "tapPass observes intermediate values without changing pipeline output" $ do
      seen <- newIORef (the (List String) [])
      let passAIO : PassT Int IO String
          passAIO = MkPass $ \a => ok (show a)
          passBIO : PassT String IO String
          passBIO = MkPass $ \t => ok (t ++ "!!")
          tap : PassT String IO String
          tap = tapPass $ \x => do
            modifyIORef seen (x ::)
            ok ()
          comp = passAIO |> tap |> passBIO
      result <- runResultIO (comp.runPass 4)
      vals   <- readIORef seen
      b1 <- case result of
              Right v => assertEqual "4!!" v
              Left e  => do
                report $ putStrLn "\tunexpected failure: \{showErrors e}"
                pure False
      b2 <- assertEqual ["4"] vals
      pure (b1 && b2)

  -- traceTapPass
  , test "traceTapPass keeps pipeline output unchanged" $
      runOk "4!!" (passA |> traceTapPass id |> passB) 4

  -- Complex intermediate types: String -> Nat -> (Nat,Nat) -> String
  , test "String->String pipeline via Nat and (Nat,Nat): non-empty input" $
      -- "hello" has length 5 => (5, 10) => "5/10"
      runOk "5/10" stringPipeline "hello"

  , test "String->String pipeline via Nat and (Nat,Nat): empty input" $
      -- "" has length 0 => (0, 0) => "0/0"
      runOk "0/0" stringPipeline ""

  , test "String->String pipeline via Nat and (Nat,Nat): two-character input" $
      -- "hi" has length 2 => (2, 4) => "2/4"
      runOk "2/4" stringPipeline "hi"

  , test "failure in a middle stage of a complex pipeline short-circuits" $
      let failOnLong : Pass Nat (Nat, Nat)
          failOnLong = MkPass $ \n =>
            if n > 3
              then failure absurdMetadata Absurd "input too long"
              else ok (n, n * 2)
          pipe = charCount |> failOnLong |> formatRatio
      -- "hello" has length 5 > 3, so failOnLong fires and formatRatio is never reached
      in runFails pipe "hello"
  ]

--------------------------------------------------------------------------------
-- Suite entry point
--------------------------------------------------------------------------------

public export
tests : IO Bool
tests = suite "Serene.Pipeline" pipelineTests
