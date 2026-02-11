{-# LANGUAGE StrictData #-}
{-# LANGUAGE TemplateHaskell #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2026,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Compiler.State where

import Control.Lens hiding (Context, List)
import Serene.Compiler.Core
import Serene.Expression


data CompilerState = CompilerState
  { root :: Env,
    inNS :: Text
  }
  deriving stock (Eq, Show)


$(makeLenses ''CompilerState)
