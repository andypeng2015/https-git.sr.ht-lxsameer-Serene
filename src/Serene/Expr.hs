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
module Serene.Expr where

data Location = At file offset

class Context where
  lookup :: a -> Maybe ex
  location :: ex -> Location

class Expression a where
  geType :: a -> SType

data Symbol
  = Symbol
      -- Namespace
      !(Maybe Text)
      -- Symbol itself
      Text
  deriving stock (Eq, Ord, Show)

data Number
  = NInt !Integer
  | NDouble !Double
  deriving stock (Eq, Ord, Show)

data Identifier
  = Identifier
      -- Namespace
      !(Maybe Text)
      -- Symbol itself
      Text
  deriving stock (Eq, Ord, Show)
