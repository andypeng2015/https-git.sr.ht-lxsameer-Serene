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
import Data.Map qualified as M
import Serene.Builtins qualified as B
import Serene.Expr


data CompilerState = CompilerState
  { rootEnv :: !Env,
    inNS :: !Text
  }


$(makeLenses ''CompilerState)


defaultEnv :: Env
defaultEnv =
  Env
    { nsName = "serene.core",
      level = 0,
      parent = Nothing,
      root = Nothing,
      symTable = B.builtins,
      typeTable = M.empty,
      imports = M.empty
    }


makeCompilerState :: CompilerState
makeCompilerState =
  CompilerState
    { rootEnv = defaultEnv,
      inNS = "serene.core"
    }

-- instance Context CompilerState where
--   lookup CompilerState {rootEnv = env, namespaces = nsTable} (Symbol (Just ns) name) = case M.lookup ns nsTable of
--     Nothing -> Err
