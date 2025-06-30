{-# LANGUAGE TemplateHaskell #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Compiler.State where

import Control.Lens hiding (Context, List)
import Serene.Expression


data CompilerState = CompilerState
  { rootEnv :: Env,
    inNS :: Text
  }


$(makeLenses ''CompilerState)
