{-# LANGUAGE DataKinds #-}
{-# LANGUAGE DeriveAnyClass #-}
{-# LANGUAGE StrictData #-}
{-# LANGUAGE TypeFamilies #-}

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


-- data Family (a :: Type) (b :: a -> Type) where
--   Family :: (a -> b) -> Family a (a -> b)

-- data Pi (a :: Type) (b :: a -> Type) where
--   Pi :: (IsType a, IsType b) => a -> b -> Pi a (a -> Type)

-- data Pi (a :: Type) (b :: a -> Type) = forall x. (x :: a) => Pi (b xu)

data Pi a b where
  Pi :: (IsType a, HasMetadata m, Expr b) => m -> a -> Lambda a b -> Pi a b


-- instance IsType (Pi a b) where
--   type Intro (Pi a b) = forall x. b x
--   type Elim (Pi a b) = Pi a b -> forall x. b x

--   intro _ = \x -> error "Pi-intro"
--   elim _ = \h x -> error "Pi-elim"

data Lambda a b where
  Lambda :: (Expr a, Expr b) => Metadata -> Maybe Identifier -> a -> b -> Lambda a b


instance HasMetadata (Lambda a b) where
  metadata (Lambda m _ _ _) = m


instance Printable (Lambda a b) where
  print :: Lambda a b -> Text
  print (Lambda _ name params body) =
    case name of
      Nothing -> "(λ " <> print params <> print body <> ")"
      Just fnName -> "(def " <> fnName <> " (λ " <> print params <> print body <> "))"
    where
      printElems :: (Expr a) => [a] -> Text
      printElems [] = ""
      printElems (e : es) = print e <> printElems es


class AAA a where
  hh :: a -> Bool


data A = A deriving stock (Show)
data B = B deriving stock (Show)


instance AAA A where
  hh _ = True


instance AAA B where
  hh _ = False


hhh :: forall a. (AAA a) => [a] -> [Text]
hhh = map (show @Text . hh)
