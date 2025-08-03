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
import Serene.Result


type PassT m = StateT CompilerState (ResultT m)
type Pass = PassT Identity


type Pipeline m a b =
  CompilerState -> a -> m (b, CompilerState)


printerPass :: (Show a) => a -> PassT IO Text
printerPass x = StateT $ \st -> printInput st
  where
    printInput :: CompilerState -> ResultIO (Text, CompilerState)
    printInput compilerState = ok (show @Text x, compilerState)


run :: (Monad m) => CompilerState -> Pipeline m a b -> a -> m (b, CompilerState)
run compilerState pipeline = pipeline compilerState
