-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-3.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Serene.Compiler where

import Data.Map qualified as M
import Serene.Expr


-- data CompilerState = CompilerState
--   { rootEnv :: !Env,
--     namespaces :: !(M.Map Text Namespace),
--     inNS :: !Namespace
--   }

-- instance Context CompilerState where
--   lookup CompilerState {rootEnv = env, namespaces = nsTable} (Symbol (Just ns) name) = case M.lookup ns nsTable of
--     Nothing -> Err
