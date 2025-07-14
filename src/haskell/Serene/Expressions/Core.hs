{-# LANGUAGE DataKinds #-}
{-# LANGUAGE TypeFamilies #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Expressions.Core (
  module Serene.Environment,
  module Serene.Metadata,
  module Serene.Utils,
  HasType (..),
  -- Readable (..),
  Printable (..),
  Evaluable (..),
  IsType (..),
  Expr,
) where

import Serene.Environment
import Serene.Metadata
import Serene.Utils


-------------------------------------------------------------------------------
--- TypeClasses
-------------------------------------------------------------------------------
class IsType (f :: Type) where
  -- | how you *introduce* elements of f
  type Intro f :: Type


  -- | how you *eliminate* elements of f
  type Elim f :: Type


  -- | introduction form
  intro :: Proxy f -> Intro f -- Proxy is here to let GHC know how to infer `f`


  -- | elimination form
  elim :: Proxy f -> Elim f


-- TODO: Maybe use this class to make the reader scalable
-- class Readable r where
--   read :: r -> Parser r

class HasType a where
  typeOf :: (IsType b) => a -> b


-- Why not only Show? I want Show to be for internal use like displaying
-- error messages and such and Print to be Serene specific and the Lisp
-- print
class Printable a where
  print :: a -> Text


class (HasMetadata e, HasType e) => Evaluable e where
  eval :: (Env env v) => env -> e -> Result (e, v)


type Expr t = (HasType t, Printable t, Evaluable t, HasMetadata t, Show t, Eq t)
