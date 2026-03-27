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
||| * Consumes a value of type `a`
||| * Produces a value of type `b`
||| * Executes inside a monadic context `m`
||| * May fail using the `ResultT` effect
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
||| pipeline : Pass Text Typed
||| pipeline = parse |> elaborate |> typecheck
||| ```
|||
module Serene.Pipeline

import Serene.Core
import Debug.Trace

%hide Prelude.Ops.infixl.(|>)

-------------------------------------------------------------------------------
-- Pass Type
-------------------------------------------------------------------------------

||| A single compilation pass transforming a value of type `a` into a value of
||| type `b`, running inside the monad `m` and able to fail with an `ErrorList`.
|||
||| @ a The input type (e.g. a source string, a list of `Syntax` nodes, a typed AST).
||| @ m The inner monad.  Use `Identity` for pure passes (see `Pass`) and `IO`
|||     for passes that need effects such as file reads or external tool calls.
||| @ b The output type produced on success.
|||
||| Passes are composed left-to-right with `|>` when both sides share the same
||| monad, or with `|=>` when the left pass needs to be lifted into a larger
||| monad.  Run the assembled pipeline with `runPass`.
public export
record PassT (a : Type) (m : Type -> Type) (b : Type) where
  constructor MkPass
  ||| Run this pass on an input value, returning either an `ErrorList` or the
  ||| transformed output inside `m`.
  runPass : a -> ResultT m b

||| A pure pass that does not require an external monadic context.
|||
||| This is a specialization of 'PassT' to 'Identity'.
public export
Pass : Type -> Type -> Type
Pass a b = PassT a Identity b


public export
Monad m => Functor (PassT a m) where
  map f p = MkPass $ \a => do
    b <- p.runPass a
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
|||   3. If it fails, stop immediately and propagate the failure. Checkout 'Serene.Result'
|||
||| The operator associates to the left.
public export
(|>) : Monad m => PassT a m b -> PassT b m c -> PassT a m c
pa |> pb = MkPass $ \a => do
  b <- pa.runPass a
  pb.runPass b


export infixl 9 |=>
||| Compose two passes that contain  different inner monads,
||| lifting the first pass into the monad of the second.
|||
||| Requires a natural transformation from `m` to `n` via `TransformResult`.
|||
||| Example:
||| ```idris2
||| passA : Pass a b
||| passB : PassT a IO b
|||
||| passC : PassT a IO b
||| passC =  passA |=> passB
||| ```
public export
(|=>) : Monad m => Monad n => TransformResult m n =>
        PassT a m b ->
        PassT b n c ->
        PassT a n c
pf |=> pg = MkPass $ \a => ((transform . pf.runPass) >=> pg.runPass) a

-------------------------------------------------------------------------------
-- Passes
-------------------------------------------------------------------------------

public export
showPass : Show a => Pass a String
showPass = MkPass printInput
  where
    printInput : Show b => b -> Result String
    printInput = ok . show


-------------------------------------------------------------------------------
-- Helper functions
-------------------------------------------------------------------------------

||| Construct a simple non-failing pass.
|||
||| This is a convenience helper for wrapping pure functions
||| that cannot fail.
|||
||| Example:
|||
||| ```idris2
||| second : Pass (a, b) b
||| second = makePass snd
||| ```
|||
||| Use this when:
|||
|||   * The transformation is total
|||   * No effectful computation is required
|||   * No error handling is necessary
public export
makePass : (a -> b) -> Pass a b
makePass f = MkPass $ \a => ok (f a)


||| Identity pass that lets you observe values flowing through a pipeline.
|||
||| This is useful for debugging or instrumentation where we want to
||| 'tap' into the current value without changing it.
|||
||| Example:
|||
||| ```idris2
||| pipeline : PassT Input IO Output
||| pipeline =
|||   parse
|||     |> tapPass (liftIO . putStrLn . ("after parse: " ++) . show)
|||     |> lower
|||     |> tapPass (liftIO . putStrLn . ("after lower: " ++) . show)
||| ```
public export
tapPass : Monad m => (a -> ResultT m ()) -> PassT a m a
tapPass tap = MkPass $ \a => do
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
|||
||| Useful in pure pipelines where `HasIO` is not available.
public export
traceTapPass : Monad m => (a -> String) -> PassT a m a
traceTapPass render = tapPass $ \a => ok $ trace "[TAP] \{render a}" ()
