{-# LANGUAGE DeriveAnyClass #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Environment where

import Data.List qualified as L


type Identifier = Text


data Environment a = Environment
  { parent :: Maybe (Environment a),
    syms :: [(Identifier, a)]
  }
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


lookup :: Environment a -> Identifier -> Maybe a
lookup (Environment {syms = s}) sym = L.lookup sym s


define :: Environment a -> Identifier -> a -> Environment a
define e@(Environment {syms = s}) identifier value = e {syms = (identifier, value) : s}
