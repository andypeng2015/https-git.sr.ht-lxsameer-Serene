{-# LANGUAGE DataKinds #-}
{-# LANGUAGE GADTs #-}

-- |
-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-3.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  alpha
-- Portability :  portable
module Serene.Semantics where

import Data.Map qualified as M
import Serene.Reader qualified as R


class Expression where
  eval :: Expression -> Maybe Expression

data Environment = Environment
  { context :: M.Map Int Expression,
    parent_ :: Env
  }


-- data Expr =
--   MkSymbol Ctx Symbol | MkNumber Ctx
