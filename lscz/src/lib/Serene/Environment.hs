{-# LANGUAGE DeriveAnyClass #-}
{-# LANGUAGE StrictData #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2026,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Environment where

import Data.List qualified as L


type Identifier = Text


class Env e v where
  lookup :: e -> Identifier -> Maybe v
  define :: e -> Identifier -> v -> e


data Environment a = Environment
  { parent :: Maybe (Environment a),
    syms :: [(Identifier, a)]
  }
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


instance Env (Environment a) a where
  lookup (Environment {syms = s}) sym = L.lookup sym s
  define e@(Environment {syms = s}) identifier value = e {syms = (identifier, value) : s}
