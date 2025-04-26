{-# LANGUAGE DataKinds #-}
{-# LANGUAGE DeriveAnyClass #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2024,
License     :  GPL-3.0-only (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Expression (
  Type (..),
  Value (..),
  Expr (..),
  Atom (..),
  Fn (..),
  BuiltinFn (..),
  Env,
  Print (..),
  mkEmptyEnv,
  mkEnv,
  module Serene.Environment,
) where

import Data.Text (intercalate)
import Serene.Environment
import Serene.Errors
import Serene.Metadata
import Text.Show qualified as S
import Prelude hiding (Type, absurd, intercalate, print, universe)


type Env = Environment Value


mkEmptyEnv :: Maybe Env -> Env
mkEmptyEnv parent_ = Environment parent_ []


mkEnv :: Maybe Env -> [(Identifier, Value)] -> Env
mkEnv parent_ init_ = Environment parent_ init_


-------------------------------------------------------------------------------
--- Expressions and Values
-------------------------------------------------------------------------------

-- Why not only Show? I want Show to be for internal use like displaying
-- error messages and such and Print to be Serene specific and the Lisp
-- print
class (Show a) => Print a where
  print :: a -> Text


data Atom = Atom Identifier
  deriving stock (Eq, Show, Generic, Ord)
  deriving anyclass (NFData)


instance Print Atom where
  print (Atom t) = t


data Fn = Fn Expr Expr
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


instance Print Fn where
  print (Fn param body) = "((λ " <> show param <> ") " <> show body <> ")"


data Type
  = TAtom
  | TList
  | TUniverse Natural
  | TFn Type Type
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


instance Print Type where
  print TAtom = "Atom"
  print TList = "List"
  print (TUniverse n) = "Universe" <> show n
  print (TFn param ret) = "(-> " <> show param <> " " <> show ret <> ")"


data Expr
  = EAtom Metadata Atom
  | EQuote Metadata Expr
  | EList Metadata [Expr]
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


instance HasMetadata Expr where
  metadata (EAtom m _) = m
  metadata (EQuote m _) = m
  metadata (EList m _) = m


instance Print Expr where
  print (EAtom _ sym) = print sym
  print (EList _ exprs) = "(" <> intercalate " " (map print exprs) <> ")"
  print (EQuote _ e) = "'" <> print e


data BuiltinFn = BuiltinFn Identifier (Metadata -> Env -> Value -> Result (Env, Value))
  deriving stock (Generic)
  deriving anyclass (NFData)


instance S.Show BuiltinFn where
  show :: BuiltinFn -> String
  show (BuiltinFn name _) = toString name


instance Eq BuiltinFn where
  (BuiltinFn name _) == (BuiltinFn name' _) = name == name'


data Value
  = VAtom Metadata Atom
  | VFn Metadata Env Fn
  | VBuiltinFn Metadata BuiltinFn
  | VQuote Metadata Expr
  | VType Metadata Type
  | VNil Metadata
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


instance HasMetadata Value where
  metadata (VAtom m _) = m
  metadata (VFn m _ _) = m
  metadata (VQuote m _) = m
  metadata (VType m _) = m
  metadata (VBuiltinFn m _) = m
  metadata (VNil m) = m


instance Print Value where
  print (VAtom _ sym) = print sym
  print (VFn _ _ fn) = print fn
  print (VQuote _ e) = "'" <> print e
  print (VType _ t) = "'" <> print t
  print (VBuiltinFn _ (BuiltinFn name _)) = name
  print (VNil _) = "nil"
