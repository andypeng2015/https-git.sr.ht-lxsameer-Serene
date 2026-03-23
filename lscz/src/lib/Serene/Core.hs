{-# LANGUAGE DataKinds #-}
{-# LANGUAGE TypeFamilies #-}

-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2026,
-- License     :  GPL-3.0-or-later (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  Alpha
-- Portability :  portable
module Serene.Core (
  Identifier,
  NamespaceName,
  HasNamespace (..),
  replShow,
  module Serene.Errors,
  module Serene.Metadata,
  module Serene.Result,
) where

import Serene.Errors
import Serene.Metadata
import Serene.Result
import Prelude hiding (absurd, intercalate)


type Identifier = Text
type NamespaceName = Text


class HasNamespace a where
  getNamespaceName :: a -> NamespaceName


replShow :: (Show a) => Result a -> IO ()
replShow a = case (runIdentity . runResultT) a of
  Left es -> putTextLn $ showErrors es
  Right x -> putTextLn $ show x
