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

import Control.Monad.Free
import Serene.Compiler.State
import Serene.Result
import Text.Show qualified as S


{- $header

Each pass represent a step in the compiler transformation of
different layers of abstractions.

Here is a simple example on how to define new passes:

> examplePassA :: Pass Text Int
> t1 = Pass "A" run
>   where
>     run :: PassFn Text Int
>     run e _ = ok (e, 32)
>
>
> examplePassB :: Pass Int Text
> examplePassB = Pass "B" run
>   where
>     run :: PassFn Int Text
>     run e input = ok (e, (show @Text input))
>
> composedPass :: Pass Text Text
> composedPass = examplePassA |> examplePassB |> examplePassA
-}


type PassFn a b = CompilerState -> a -> ResultIO (CompilerState, b)


data Pass a b = Pass Text (PassFn a b)


instance S.Show (Pass a b) where
  show :: Pass a b -> String
  show (Pass name _) = toString name


(|>) :: Pass a b -> Pass b c -> Pass a c
(Pass n f) |> (Pass n' f') = Pass (n <> " => " <> n') runner
  where
    runner e input = do
      (e', result) <- f e input
      f' e' result


infixl 9 |>


printerPass :: (Show a) => Pass a Text
printerPass = Pass "Printer" runFn
  where
    runFn :: (Show a) => PassFn a Text
    runFn compilerState input = ok (compilerState, show @Text input)


run :: CompilerState -> Pass a b -> a -> ResultIO (CompilerState, b)
run compilerState (Pass _ p) input = do
  (compilerState', result) <- p compilerState input
  ok (compilerState', result)
