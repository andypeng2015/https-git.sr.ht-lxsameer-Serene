{-# LANGUAGE TemplateHaskell #-}

-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2025,
-- License     :  GPL-3.0-or-later (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Serene.Compiler where

import Control.Lens hiding (Context, List)
import Serene.Core qualified
import Serene.Expression


data CompilerState = CompilerState
  { rootEnv :: !Env,
    inNS :: !Text
  }


$(makeLenses ''CompilerState)


rootEnvironment :: Env
rootEnvironment =
  mkEnv
    Nothing
    [ Serene.Core.stringType,
      Serene.Core.atomType,
      Serene.Core.string,
      Serene.Core.fn,
      Serene.Core.quote,
      Serene.Core.apply,
      Serene.Core.eval
      -- Serene.Core.read
    ]


makeCompilerState :: CompilerState
makeCompilerState =
  CompilerState
    { rootEnv = rootEnvironment,
      inNS = "serene.core"
    }

-- instance Context CompilerState where
--   lookup CompilerState {rootEnv = env, namespaces = nsTable} (Symbol (Just ns) name) = case M.lookup ns nsTable of
--     Nothing -> Err
