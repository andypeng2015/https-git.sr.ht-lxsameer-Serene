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
import Serene.Expr


data CompilerState = CompilerState
  { rootEnv :: !Env,
    inNS :: !Text
  }


$(makeLenses ''CompilerState)


builtins :: M.Map Text Expr
builtins =
  M.fromList
    [ ("define", Str (metadataAt "serene.core" 0 0) "defineE"),
      ("fn", Str (metadataAt "serene.core" 0 0) "fnE")
    ]


defaultEnv :: Env
defaultEnv =
  Env
    { name = "serene.core",
      level = 0,
      parent = Nothing,
      root = Nothing,
      symTable = builtins,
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
