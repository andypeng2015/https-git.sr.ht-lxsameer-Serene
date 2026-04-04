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
||| Compiler Pipeline of LSCZ
|||
||| This module defines the core abstraction for the Serene compilation
||| pipeline.
|||
||| A pipeline is modeled as a sequence of composable transformation passes.
||| Each pass:
|||
||| * Consumes a `Graph` and a value of type `a`
||| * Produces a value of type `b`
||| * Runs in `ResultIO` (may fail or perform IO)
|||
||| The design is intentionally minimal and explicit:
||| passes are plain functions wrapped in a record
||| and composition is left-to-right using '|>'.
|||
||| This keeps the transformation flow readable and predictable.
|||
||| # Example
|||
||| ```idris2
||| parse    : Pass String Expr
||| elaborate : Pass Expr Core
||| typecheck : Pass Core Typed
|||
||| pipeline : Pass String Typed
||| pipeline = parse |> elaborate |> typecheck
||| ```
|||
module Serene.Pipeline

import Debug.Trace

import Serene.Core
import Serene.Graph

%hide Prelude.Ops.infixl.(|>)

-------------------------------------------------------------------------------
-- Pass Type
-------------------------------------------------------------------------------

||| A single compilation pass transforming a value of type `a` into a value of
||| type `b`, running in `ResultIO` and able to fail with an `ErrorList`.
|||
||| @ a The input type (e.g. a source string, a list of `Syntax` nodes, a typed AST).
||| @ b The output type produced on success.
|||
||| Every pass also receives the current `Graph`. Passes are composed
||| left-to-right with `|>`.  Run the assembled pipeline with `runPass`.
public export
record Pass (a : Type) (b : Type) where
  constructor MkPass
  ||| Run this pass on a graph and an input value, returning either an
  ||| `ErrorList` or the transformed output in `ResultIO`.
  runPass : Graph -> a -> ResultIO b



public export
Functor (Pass a) where
  map f p = MkPass $ \g, a => do
    b <- p.runPass g a
    pure $ f b


-------------------------------------------------------------------------------
-- Pipes
-------------------------------------------------------------------------------
export infixl 9 |>
||| Left-to-right composition of passes.
||| This is the primary way to build transformation pipelines.
|||
||| ```idris2
||| parse |> elaborate |> typecheck
||| ```
||| Semantics:
|||
|||   1. Run the first pass.
|||   2. If it succeeds, feed the result into the second.
|||   3. If it fails, stop immediately and propagate the failure. See 'Serene.Result'.
|||
||| The operator associates to the left.
public export
(|>) : Pass a b -> Pass b c -> Pass a c
pa |> pb = MkPass $ \g, a => do
  b <- pa.runPass g a
  pb.runPass g b

-------------------------------------------------------------------------------
-- Passes
-------------------------------------------------------------------------------

public export
showPass : Show a => Pass a String
showPass = MkPass printInput
  where
    printInput : Show b => Graph -> b -> ResultIO String
    printInput g = ok . show


-------------------------------------------------------------------------------
-- Helper functions
-------------------------------------------------------------------------------

||| Construct a pass from a total function that cannot fail.
|||
||| The `Graph` argument is ignored. Use this when the transformation
||| is pure and needs neither effects nor error handling.
|||
||| Example:
|||
||| ```idris2
||| second : Pass (a, b) b
||| second = makePass snd
||| ```
public export
makePass : (a -> b) -> Pass a b
makePass f = MkPass $ \_, a => ok (f a)


||| Identity pass that lets you observe values flowing through a pipeline.
|||
||| This is useful for debugging or instrumentation where we want to
||| 'tap' into the current value without changing it.
|||
||| Example:
|||
||| ```idris2
||| pipeline : Pass Input Output
||| pipeline =
|||   parse
|||     |> tapPass (\x => do putStrLn ("after parse: " ++ show x); ok ())
|||     |> lower
||| ```
public export
tapPass : (a -> ResultIO ()) -> Pass a a
tapPass tap = MkPass $ \g, a => do
  tap a
  ok a


-- {- |
-- Specialized tap pass that prints the current value using 'Printable'.

-- Insert this pass between pipeline stages to print each intermediate output.
-- -}
-- public export
-- printTapPass : Monad m => HasIO m => Printable a => PassT a m a
-- printTapPass = tapPass (liftIO . putStrLn  . print)



||| Specialized tap pass that emits a trace line using a custom renderer.
public export
traceTapPass : (a -> String) -> Pass a a
traceTapPass render = tapPass $ \a => ok $ trace "[TAP] \{render a}" ()
