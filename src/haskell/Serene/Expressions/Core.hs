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
  Expr,
) where

import Serene.Environment
import Serene.Metadata
import Serene.Utils


-------------------------------------------------------------------------------
--- TypeClasses
-------------------------------------------------------------------------------
class HasType a where
  typeOf :: a -> Type


-- TODO: Maybe use this class to make the reader scalable
-- class Readable r where
--   read :: r -> Parser r

-- Why not only Show? I want Show to be for internal use like displaying
-- error messages and such and Print to be Serene specific and the Lisp
-- print
class Printable a where
  print :: a -> Text


class (HasMetadata e, HasType e) => Evaluable e where
  eval :: (Env env v) => env -> e -> Result (e, v)


type Expr t = (HasType t, Printable t, Evaluable t, HasMetadata t, Show t, Eq t)
