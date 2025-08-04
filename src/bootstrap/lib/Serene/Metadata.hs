{-# LANGUAGE DataKinds #-}
{-# LANGUAGE DeriveAnyClass #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE TemplateHaskell #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Metadata where

import Control.Lens hiding (Context, List)


class HasLocation a where
  location :: a -> Location


class HasMetadata a where
  metadata :: a -> Metadata


data Location
  = At
      {-# UNPACK #-} !Int -- Start location
      {-# UNPACK #-} !Int -- Length
  deriving stock (Eq, Show, Ord, Generic)
  deriving anyclass (NFData)


-- TODO: Add a unique id to each metadata. Unique id should be node/leaf
-- in a binary tree of unique ids
data Metadata = Metadata !Text !Location
  deriving stock (Eq, Show, Ord, Generic)
  deriving anyclass (NFData)


$(makeLenses ''Metadata)


instance HasMetadata Metadata where
  metadata = id


instance HasLocation Metadata where
  location (Metadata _ loc) = loc


metadataAt :: Text -> Int -> Int -> Metadata
metadataAt ns_ pos len = Metadata ns_ $ At pos len


absurdMetadata :: Metadata
absurdMetadata = Metadata "serene.internals" $ At 0 0
