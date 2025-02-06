{-# LANGUAGE TemplateHaskell #-}

-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-3.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Serene.Compiler where

import Control.Lens hiding (Context, List)
import Serene.Expression


data CompilerState = CompilerState
  { rootEnv :: !Env,
    inNS :: !Text
  }


$(makeLenses ''CompilerState)


defaultEnv :: Env
defaultEnv = mkEmptyEnv "serene.core" Nothing


makeCompilerState :: CompilerState
makeCompilerState =
  CompilerState
    { rootEnv = defaultEnv,
      inNS = "serene.core"
    }

-- instance Context CompilerState where
--   lookup CompilerState {rootEnv = env, namespaces = nsTable} (Symbol (Just ns) name) = case M.lookup ns nsTable of
--     Nothing -> Err
