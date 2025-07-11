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
module Serene.Expressions.List where

import Data.Text (intercalate)
import Serene.Expressions.Core
import Prelude hiding (intercalate, print)


data List where
  List :: (Expr a) => Metadata -> [a] -> List


instance HasMetadata List where
  metadata (List m _) = m


instance Printable List where
  print (List _ exprs) = "(" <> intercalate " " (map print exprs) <> ")"


list :: (Expr a) => Metadata -> [a] -> List
list m exprs = List m exprs
