{-# LANGUAGE ImportQualifiedPost #-}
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

import Serene.Compiler.State
import Serene.Expression (Printable (..))
import Serene.Result
import Prelude hiding (print)


type PassT m = StateT CompilerState (ResultT m)
type Pass = PassT Identity


type Pipeline m a b =
  CompilerState -> a -> m (b, CompilerState)


textPrinterPass :: (Show a) => a -> PassT IO Text
textPrinterPass x = StateT $ \st -> printInput st
  where
    printInput :: CompilerState -> ResultIO (Text, CompilerState)
    printInput compilerState = ok (show @Text x, compilerState)


debugPrinterPass :: (Printable a) => a -> PassT IO Text
debugPrinterPass x = StateT $ \st -> printInput st
  where
    printEntry :: (Printable a) => a -> Text
    printEntry e = "Repr: \n" <> show @Text e <> "\n\n" <> (toText . print) e
    printInput :: CompilerState -> ResultIO (Text, CompilerState)
    printInput compilerState = ok (printEntry x, compilerState)


printerPass :: (Printable a) => a -> PassT IO Text
printerPass x = StateT $ \st -> printInput st
  where
    printEntry :: (Printable a) => a -> Text
    printEntry = toText . print
    printInput :: CompilerState -> ResultIO (Text, CompilerState)
    printInput compilerState = ok (printEntry x, compilerState)


run :: (Monad m) => CompilerState -> Pipeline m a b -> a -> m (b, CompilerState)
run compilerState pipeline = pipeline compilerState
