{-# LANGUAGE DataKinds #-}
{-# LANGUAGE DeriveAnyClass #-}
{-# LANGUAGE StrictData #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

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
  Str (..),
  HasType (..),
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
mkEnv = Environment


-------------------------------------------------------------------------------
--- Expressions and Values
-------------------------------------------------------------------------------

-- Why not only Show? I want Show to be for internal use like displaying
-- error messages and such and Print to be Serene specific and the Lisp
-- print
class (Show a) => Print a where
  print :: a -> Str


newtype Atom = Atom Identifier
  deriving stock (Eq, Show, Generic, Ord)
  deriving anyclass (NFData)


instance Print Atom where
  print (Atom t) = Str t


data Fn = Fn [Expr] Expr
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


data InductiveType = InductiveType Identifier [] [Constructor]
data Constructor = Ctor Identifier Type


instance Print Fn where
  print (Fn params body) = "((λ " <> show params <> ") " <> show body <> ")"


-- | Str is just a wrapper around Text but we need it to handle Lisp `print`
newtype Str = Str Text
  deriving stock (Eq, Show, Ord, Generic)
  deriving anyclass (NFData)


instance IsString Str where
  fromString = Str . fromString


instance Semigroup Str where
  Str x <> Str y = Str $ x <> y


instance ToText Str where
  toText (Str t) = t


-------------------------------------------------------------------------------
--- Type stuff
-------------------------------------------------------------------------------

data Type
  = TAtom
  | TList
  | TUniverse Natural
  | TString
  | TFn [Type] Type
  | TUnit
  | TQuote
  | TQuasiQuote
  | TVector
  | TConstructor Type
  | TPlaceholder
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


class HasType a where
  typeOf :: a -> Type


instance HasType Type where
  typeOf TAtom = TUniverse 0
  typeOf TList = TUniverse 0
  typeOf (TUniverse n) = TUniverse $ n + 1
  typeOf TString = TUniverse 0
  typeOf (TFn _ _) = TUniverse 0
  typeOf TUnit = TUniverse 0
  typeOf TQuote = TUniverse 0
  typeOf TQuasiQuote = TUniverse 0
  typeOf TVector = TUniverse 0
  typeOf TPlaceholder = TUniverse 0


instance Print Type where
  print TAtom = "Atom"
  print TList = "List"
  print TVector = "Vector"
  print (TUniverse n) = "Universe" <> show n
  print (TFn param ret) = "(-> " <> show param <> " " <> show ret <> ")"
  print TString = "String"
  print TUnit = "Unit"
  print TQuote = "Quote"
  print TQuasiQuote = "QuasiQuote"
  print TPlaceholder = "It's type placeholder. If you're seeing this report it as a bug"


-- typeCheck :: (HasType expected, HasType got) => Env -> expected -> got -> Result ()
-- typeCheck env expected got = do
--   if getType expected == getType got
--     then ok ()
--     else failWithTypeMismatch

-------------------------------------------------------------------------------
--- Expr
-------------------------------------------------------------------------------

data Expr
  = EAtom Metadata Atom
  | EQuote Metadata Expr
  | EQuasiQuote Metadata Expr
  | EList Metadata [Expr]
  | EVector Metadata [Expr]
  | EString Metadata Text
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


instance HasMetadata Expr where
  metadata (EAtom m _) = m
  metadata (EQuote m _) = m
  metadata (EQuasiQuote m _) = m
  metadata (EList m _) = m
  metadata (EString m _) = m
  metadata (EVector m _) = m


instance HasType Expr where
  typeOf (EAtom _ _) = TAtom
  typeOf (EQuote _ _) = TQuote
  typeOf (EQuasiQuote _ _) = TQuote
  typeOf (EList _ _) = TList
  typeOf (EString _ _) = TString
  typeOf (EVector _ _) = TVector


instance Print Expr where
  print (EAtom _ sym) = print sym
  print (EList _ exprs) = Str $ "(" <> intercalate " " (map (strToText . print) exprs) <> ")"
    where
      strToText (Str s) = s
  print (EVector _ exprs) = Str $ "[" <> intercalate " " (map (strToText . print) exprs) <> "]"
    where
      strToText (Str s) = s
  print (EQuote _ e) = "'" <> print e
  print (EQuasiQuote _ e) = "`" <> print e
  print (EString _ content) = "\"" <> Str content <> "\""


data BuiltinFn = BuiltinFn Identifier (Metadata -> Env -> [Expr] -> Result (Env, Value))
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
  | VString Metadata Str
  | VCtor Metadata Constructor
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
  metadata (VString m _) = m


instance Print Value where
  print (VAtom _ sym) = print sym
  print (VFn _ _ fn) = print fn
  print (VQuote _ e) = "'" <> print e
  print (VType _ t) = "'" <> print t
  print (VBuiltinFn _ (BuiltinFn name _)) = Str name
  print (VNil _) = "nil"
  print (VString _ content) = content


instance HasType Value where
  typeOf (VAtom _ _) = TAtom
  typeOf (VQuote _ _) = TQuote
  typeOf (VString _ _) = TString
  typeOf (VNil _) = TUnit
  typeOf (VBuiltinFn _ _) = TPlaceholder
  typeOf (VFn {}) = TPlaceholder
  typeOf (VType _ t) = typeOf t
