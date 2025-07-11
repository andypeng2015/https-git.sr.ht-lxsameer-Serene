{-# LANGUAGE DeriveAnyClass #-}
{-# LANGUAGE StrictData #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Expressions.Atom where

import Serene.Expressions.Core
import Prelude hiding (print)


data Atom = Atom Metadata Identifier
  deriving stock (Eq, Show, Generic, Ord)
  deriving anyclass (NFData)


instance HasMetadata Atom where
  metadata (Atom m _) = m


instance Printable Atom where
  print (Atom _ t) = t
