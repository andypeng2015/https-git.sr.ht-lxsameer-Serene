{-# LANGUAGE StrictData #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Compiler.Core where

import Serene.Result


type Verbosity = Int8


-- TODO: Create an actual logger
data Logger = Logger


data Config = Config
  { verbosity :: Verbosity,
    logger :: Logger
  }

-- type Compiler pipeline state result = Config -> pipeline -> (state -> result)
