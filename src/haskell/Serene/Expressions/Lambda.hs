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
module Serene.Expressions.Lambda where

import Serene.Expressions.Core
import Prelude hiding (print)


data Lambda where
  Lambda :: (Expr a) => Metadata -> Maybe Identifier -> [a] -> a -> Lambda


instance HasMetadata Lambda where
  metadata (Lambda m _ _ _) = m


instance Printable Lambda where
  print :: Lambda -> Text
  print (Lambda _ name params body) =
    case name of
      Nothing -> "(λ " <> printElems params <> print body <> ")"
      Just fnName -> "(def " <> fnName <> " (λ " <> printElems params <> print body <> "))"
    where
      printElems :: (Expr a) => [a] -> Text
      printElems [] = ""
      printElems (e : es) = print e <> printElems es
