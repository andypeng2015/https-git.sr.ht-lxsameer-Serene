{-# LANGUAGE StrictData #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2026,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable

= Overview

This module defines the core abstraction for the Serene compilation
pipeline.

A pipeline is modeled as a sequence of composable transformation passes.
Each pass:

  * Consumes a value of type @a@
  * Produces a value of type @b@
  * Executes inside a monadic context @m@
  * May fail using the 'ResultT' effect

The design is intentionally minimal and explicit:
passes are plain functions wrapped in a record
and composition is left-to-right using '|>'.

This keeps the transformation flow readable and predictable.

== Example

@
parse    :: Pass Text Expr
elaborate :: Pass Expr Core
typecheck :: Pass Core Typed

pipeline :: Pass Text Typed
pipeline = parse |> elaborate |> typecheck
@
-}
module Serene.Pipeline where

import Control.Monad
import Serene.HighLevel.Expression (Printable (..))
import Serene.Result
import Prelude hiding (print)


newtype PassT a m b = Pass {runPass :: (Monad m) => a -> ResultT m b}


{- |
A pure pass that does not require an external monadic context.

This is a specialization of 'PassT' to 'Identity'.
-}
type Pass a b = PassT a Identity b


instance (Monad m) => Functor (PassT a m) where
  fmap f (Pass g) = Pass $ \a -> do
    b <- g a
    pure $ f b


infixl 9 |>


{- |
Left-to-right composition of passes.

This is the primary way to build transformation pipelines.

@
parse |> elaborate |> typecheck
@

Semantics:

  1. Run the first pass.
  2. If it succeeds, feed the result into the second.
  3. If it fails, stop immediately and propagate the failure. Checkout 'Serene.Result'

The operator associates to the left.
-}
(|>) :: PassT a m b -> PassT b m c -> PassT a m c
pa |> pb = Pass $ \a -> do
  b <- runPass pa a
  runPass pb b


infixl 9 |>>


{- | Compose two passes that contain  different inner monads,
lifting the first pass into the monad of the second.

Requires a natural transformation from @m@ to @n@ via @TransformResult@.

Example:

passA :: Pass a b
passB :: PassT a IO b

passC :: PassT a IO b
passC =  passA |>> passB
-}
(|>>) ::
  (Monad m, Monad n, TransformResult m n) =>
  PassT a m b ->
  PassT b n c ->
  PassT a n c
Pass f |>> Pass g = Pass $ \a -> ((transform . f) >=> g) a


showPass :: (Show a) => Pass a Text
showPass = Pass printInput
  where
    printInput :: (Show a) => a -> Result Text
    printInput x = ok $ show @Text x


debugPrinterPass :: (Printable a) => Pass a Text
debugPrinterPass = Pass printInput
  where
    printEntry :: (Printable a) => a -> Text
    printEntry e = "Repr: \n" <> show e <> "\n\n" <> (toText . print) e

    printInput :: (Printable a) => a -> Result Text
    printInput = ok . printEntry


printerPass :: (Printable a) => Pass a Text
printerPass = Pass printInput
  where
    printEntry :: (Printable a) => a -> Text
    printEntry = toText . print
    printInput :: (Printable a) => a -> Result Text
    printInput = ok . printEntry


{- |
Construct a simple non-failing pass.

This is a convenience helper for wrapping pure functions
that cannot fail.

Example:

@
second :: Pass (a, b) b
second = makePass snd
@

Use this when:

  * The transformation is total
  * No effectful computation is required
  * No error handling is necessary
-}
makePass :: (a -> b) -> Pass a b
makePass f = Pass $ \a -> ok (f a)


{- |
Identity pass that lets you observe values flowing through a pipeline.

This is useful for debugging or instrumentation where we want to
"tap" into the current value without changing it.

Example:

@
pipeline :: PassT Input IO Output
pipeline =
  parse
    |> tapPass (liftIO . putTextLn . ("after parse: " <>) . show)
    |> lower
    |> tapPass (liftIO . putTextLn . ("after lower: " <>) . show)
@
-}
tapPass :: (Monad m) => (a -> ResultT m ()) -> PassT a m a
tapPass tap = Pass $ \a -> do
  tapped <- tap a
  tapped `seq` ok a


{- |
Specialized tap pass that prints the current value using 'Printable'.

Insert this pass between pipeline stages to print each intermediate output.
-}
printTapPass :: (MonadIO m, Printable a) => PassT a m a
printTapPass = tapPass (liftIO . putTextLn . toText . print)


{- |
Specialized tap pass that emits a trace line using a custom renderer.

Useful in pure pipelines where `MonadIO` is not available.
-}
traceTapPass :: (Monad m) => (a -> Text) -> PassT a m a
traceTapPass render = tapPass $ \a -> ok $ trace (toString $ "[TAP] " <> render a) ()
