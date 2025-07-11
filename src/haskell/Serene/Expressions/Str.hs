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


newtype Str = Str Text
  deriving stock (Eq, Show, Ord, Generic)
  deriving anyclass (NFData)


instance IsString Str where
  fromString = Str . fromString


instance Semigroup Str where
  Str x <> Str y = Str $ x <> y


instance ToText Str where
  toText (Str t) = t


instance Printable Str where
  print (Str t) = "\"" <> t <> "\""
