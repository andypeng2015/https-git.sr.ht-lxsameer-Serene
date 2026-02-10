{-# LANGUAGE StrictData #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Pipeline where

import Serene.Expression (Printable (..))
import Serene.Result
import Prelude hiding (print)


newtype PassT a m b = Pass {runPass :: (Monad m) => a -> ResultT m b}


type Pass a b = PassT a Identity b


instance (Monad m) => Functor (PassT a m) where
  fmap f (Pass g) = Pass $ \a -> do
    b <- g a
    pure $ f b


infixl 1 >>>
(>>>) :: PassT a m b -> PassT b m c -> PassT a m c
pa >>> pb = Pass $ \a -> do
  b <- runPass pa a
  runPass pb b


newtype PipelineT a m b = Pipeline {runPipeline :: (Monad m) => a -> ResultT m b}
type Pipeline a b = PipelineT a Identity b


-- type Pipeline m a b =
--   CompilerState -> a -> m (b, CompilerState)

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
