{-# LANGUAGE DerivingStrategies #-}
{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE QuasiQuotes #-}
-- |
-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-2.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  experimental
-- Portability :  portable
--
-- This module provides a wrapper for the different Error
-- types.
module Serene.Errors
  ( module Serene.Errors,
    module Control.Exception,
  )
where

import Control.Exception
import Data.String.Interpolate (i)
import Data.Text
import GHC.Stack

-- | This data structure contains all the error types
-- of Serene as constructors.
data ErrType
  = Can'tConnectToDB
  | QueryFailed !Text
  | EmptyStatement !Text
  | BackendIsNotImplemented !Text
  deriving stock (Show, Read, Eq)

instance Exception ErrType

-- | A wrapper around the `ErrType` that holds more
-- information about the error. Including the call stack.
data Error = Error
  { err :: !ErrType,
    context :: !(Maybe CallStack)
  }

instance Exception Error

getErrorType :: Error -> ErrType
getErrorType Error {err} = err

instance Eq Error where
  a == b = show a == show b

instance Show Error where
  show (Error {err, context = Nothing}) = show err
  show (Error {err, context = Just c}) = [i|#{show err}\n#{prettyCallStack c}|]

throwE :: (HasCallStack) => ErrType -> Error
throwE e = Error {err = e, context = Just callStack}
