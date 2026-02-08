{-# LANGUAGE DataKinds #-}
{-# LANGUAGE DeriveAnyClass #-}
{-# LANGUAGE ImportQualifiedPost #-}
{-# LANGUAGE StrictData #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Expression where

import Control.Monad
import Data.List qualified as L
import Data.List.Split
import Serene.Metadata
import Serene.Result
import Text.Show qualified as S
import Prelude hiding (Type, absurd, first, intercalate, print, universe)


-- The original idea was to support patterns on the bootstrap version as well
-- but with the change of bootstrapping strategy the goal is not to have a
-- fullFledged Serene implementation. We just need to start hosting the compiler
-- in Serene itself as soon as possible. And complete it incrementally.
-- With that in mind, we will stick to a dynamic simple Serene'ish lisp for
-- stage zero

{- $header
Since the only user of the bootstrap version of Serene is only us, we make
some assumptions and limitations. For example:

* Certain functions have fixed aritiy, thus no currying for them
* We make some of the functions that should be builtin, into expression nodes.
This way we can make some shortcuts while keeping the semantics intact.
-}


-------------------------------------------------------------------------------
--- Lisp Environment
-------------------------------------------------------------------------------
type Identifier = Text


data Env = Env
  { -- there definitely will be more fields
    bindings :: [(Identifier, Expr)],
    depth :: Natural -- Zero means root
  }
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


-- | Look up the identifier in the environment
lookup :: Env -> Identifier -> Maybe Expr
lookup (Env {bindings = bs}) sym = L.lookup sym bs


-- | Define a new binding for the given value and return a new Environment
define :: Env -> Identifier -> Expr -> Env
define e@(Env {bindings = bs}) identifier value = e {bindings = (identifier, value) : bs}


instance Semigroup Env where
  (Env {bindings = bs, depth = d}) <> (Env {bindings = bs', depth = d'}) =
    Env
      { bindings = bs <> bs',
        -- Puts one extra layer in depth
        depth = max d d' + 1
      }


instance Monoid Env where
  mempty = Env {bindings = [], depth = 0}


-- expand :: Env -> [(Value, Value)] -> ResultIO Env
-- expand env [] = ok env
-- expand env ((param, v) : rest) =
--   case param of
--     VAtom _ _ (Atom name) -> do
--       -- Evaluate the arguments
--       expand (define env name v) rest
--     _otherwise -> todo (metadata param) $ "Make pattern matching possible for " <> show param

-------------------------------------------------------------------------------
--- Expressions and Values
-------------------------------------------------------------------------------
--- Strings
-------------------------------------------------------------------------------

-- | Str is just a wrapper around Text but we need it to handle Lisp `print`
newtype Str = Str Text
  deriving stock (Eq, Generic, Ord, Show)
  deriving anyclass (NFData)


instance IsString Str where
  fromString = Str . fromString


instance Semigroup Str where
  Str x <> Str y = Str $ x <> y


instance Monoid Str where
  mempty = Str ""


instance ToText Str where
  toText (Str t) = t


-- Why not only Show? I want Show to be for internal use like displaying
-- error messages and such and Print to be Serene specific and the Lisp
-- print
class (Show a) => Printable a where
  print :: a -> Str


-------------------------------------------------------------------------------
--- Atoms
-------------------------------------------------------------------------------

newtype Atom = Atom Identifier
  deriving stock (Eq, Generic, Ord, Show)
  deriving anyclass (NFData)


instance Printable Atom where
  print (Atom t) = Str t


-------------------------------------------------------------------------------
--- Number
-------------------------------------------------------------------------------

data Number = NI Integer | NF Double
  deriving stock (Eq, Generic, Ord, Show)
  deriving anyclass (NFData)


-------------------------------------------------------------------------------
--- Functions
-------------------------------------------------------------------------------

-- Fn Env Params Body
-- Params has to be a VSeq
data Fn = Fn Env Expr Expr
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


instance Printable Fn where
  print (Fn _ params body) = "(λ " <> print params <> " " <> print body <> ")"


-------------------------------------------------------------------------------
--- Macros
-------------------------------------------------------------------------------

-- Macro Env Params Body   (Params must be an ESeq)
data Macro = Macro Env Expr Expr
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


instance Printable Macro where
  print (Macro _ params body) = "(μ " <> print params <> " " <> print body <> ")"


-------------------------------------------------------------------------------
--- Type stuff
-------------------------------------------------------------------------------

data ExprType
  = TAtom
  | TInteger
  | TDouble
  | TList
  | TUniverse Natural
  | TString
  | TFn [ExprType] ExprType
  | TPi [ExprType] ExprType
  | TUnit
  | TQuote
  | TQuasiQuote
  | TSeq
  | TUnknown
  | TApp Expr
  | TPlaceholder
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


class HasType a where
  typeOf :: a -> ExprType


instance HasType ExprType where
  typeOf TAtom = TUniverse 0
  typeOf TInteger = TUniverse 0
  typeOf TDouble = TUniverse 0
  typeOf TList = TUniverse 0
  typeOf (TUniverse n) = TUniverse $ n + 1
  typeOf TString = TUniverse 0
  typeOf (TFn _ _) = TUniverse 0
  typeOf TUnit = TUniverse 0
  typeOf TQuote = TUniverse 0
  typeOf TQuasiQuote = TUniverse 0
  typeOf TSeq = TUniverse 0
  typeOf (TPi _ _) = TUniverse 0 -- TODO: it has to be in the level of max(args levels, return level)
  typeOf TPlaceholder = TUniverse 0
  typeOf TUnknown = TUniverse 0
  typeOf (TApp _) = TUniverse 0


instance Printable ExprType where
  print TAtom = "Atom"
  print TInteger = "Integer"
  print TDouble = "Double"
  print TList = "List"
  print TSeq = "Seq"
  print (TUniverse n) = "Universe" <> show n
  print (TFn param ret) = "(-> " <> print param <> " " <> print ret <> ")"
  print (TPi args ret) = "(Π " <> print args <> " " <> print ret <> ")"
  print TString = "String"
  print TUnit = "Unit"
  print TQuote = "Quote"
  print TQuasiQuote = "QuasiQuote"
  print TPlaceholder = "It's type placeholder. If you're seeing this report it as a bug"
  print TUnknown = "Unknown"
  print (TApp _) = "App"


instance Printable [ExprType] where
  print [] = ""
  print (t : ts) = print t <> " " <> print ts


data Literal
  = LSeq [Expr]
  | LNum Number
  | LStr Str
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


-------------------------------------------------------------------------------
--- Expr
-------------------------------------------------------------------------------

data Expr
  = EAtom Metadata Atom
  | EAnn Metadata Atom Expr
  | EQuote Metadata Expr
  | ELiteral Metadata Literal
  | EDef Metadata Expr Expr
  | ELambda Metadata Expr Expr
  | EApp Metadata Expr [Expr]
  | ENil Metadata
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


instance HasMetadata Expr where
  metadata (EAtom m _) = m
  metadata (EQuote m _) = m
  metadata (ELiteral m _) = m
  metadata (EDef m _ _) = m
  metadata (ELambda m _ _) = m
  metadata (EAnn m _ _) = m
  metadata (EApp m _ _) = m
  metadata (ENil m) = m


instance HasType Expr where
  typeOf (EAtom _ _) = TAtom
  typeOf (EAnn _ _ t) = typeOf t
  typeOf (EQuote _ _) = TQuote
  typeOf (ELiteral _ (LStr _)) = TString
  typeOf (ELiteral _ (LSeq _)) = TSeq
  typeOf (EDef _ _ e) = typeOf e
  typeOf (ELiteral _ (LNum (NI _))) = TInteger
  typeOf (ELiteral _ (LNum (NF _))) = TDouble
  typeOf (ELambda _ params body) = TFn [typeOf params] (typeOf body)
  typeOf (EApp _ f _) = TApp f
  typeOf (ENil _) = TUnit


instance Printable [Expr] where
  print es = Str $ unwords (map (toText . print) es)


instance Printable Expr where
  print (EAtom _ sym) = print sym
  print (EApp _ f arg) = "(" <> print f <> " " <> print arg <> ")"
  print (ELiteral _ (LSeq exprs)) = Str $ "[" <> unwords (map (toText . print) exprs) <> "]"
  print (EQuote _ e) = "'" <> print e
  print (ELiteral _ (LStr content)) = "\"" <> content <> "\""
  print (EDef _ name expr) = "(def " <> print name <> " " <> print expr <> ")"
  print (ELiteral _ (LNum (NI n))) = show n
  print (ELiteral _ (LNum (NF f))) = show f
  print (ELambda _ params body) = "(λ " <> print params <> " " <> print body <> ")"
  print (EAnn _ b v) = "(: " <> print b <> print v <> ")"
  print (ENil _) = "nil"
