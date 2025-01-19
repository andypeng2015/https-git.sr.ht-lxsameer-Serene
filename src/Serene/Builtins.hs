-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-3.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Serene.Builtins where

import Data.Map qualified as M
import Serene.Expr qualified as E


define :: E.Expr
define = E.Define (E.metadataAt "serene.core" 0 0)


builtins :: M.Map Text E.Expr
builtins =
  M.fromList
    [ ("define", define),
      ("fn", E.Str (E.metadataAt "serene.core" 0 0) "fnE")
    ]
