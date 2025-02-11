{-# LANGUAGE DataKinds #-}
{-# LANGUAGE DeriveAnyClass #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE TemplateHaskell #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2024,
License     :  GPL-3.0-only (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Metadata where

import Control.Lens hiding (Context, List)


data Location
  = At
      {-# UNPACK #-} !Int -- Start location
      {-# UNPACK #-} !Int -- Length
  deriving stock (Eq, Show, Ord, Generic)
  deriving anyclass (NFData)


data Metadata = Metadata !Text !Location
  deriving stock (Eq, Show, Ord, Generic)
  deriving anyclass (NFData)


$(makeLenses ''Metadata)


metadataAt :: Text -> Int -> Int -> Metadata
metadataAt ns_ pos len = Metadata ns_ $ At pos len


absurdMetadata :: Metadata
absurdMetadata = Metadata "serene.internals" $ At 0 0
