{-# LANGUAGE DataKinds #-}
{-# LANGUAGE DeriveAnyClass #-}
{-# LANGUAGE ImportQualifiedPost #-}
{-# LANGUAGE StrictData #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2026,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.HighLevel.Expression where

import Data.List qualified as L
import Serene.Core
import Prelude hiding (absurd, first, intercalate, print, universe)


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
--- Expressions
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


data Pattern
  = Var Metadata Identifier
  | Const Metadata Literal
  | Constructor Metadata [Pattern]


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
--- Expr
-------------------------------------------------------------------------------

data Literal
  = LSeq [Expr]
  | LNum Number
  | LStr Str
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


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
  metadata = \case
    EAtom m _ -> m
    EQuote m _ -> m
    ELiteral m _ -> m
    EDef m _ _ -> m
    ELambda m _ _ -> m
    EAnn m _ _ -> m
    EApp m _ _ -> m
    ENil m -> m


instance Printable [Expr] where
  print es = Str $ unwords (map (toText . print) es)


instance Printable Expr where
  print = \case
    EAtom _ sym -> print sym
    EApp _ f arg -> "(" <> print f <> " " <> print arg <> ")"
    ELiteral _ (LSeq exprs) -> Str $ "[" <> unwords (map (toText . print) exprs) <> "]"
    EQuote _ e -> "'" <> print e
    ELiteral _ (LStr content) -> "\"" <> content <> "\""
    EDef _ name expr -> "(def " <> print name <> " " <> print expr <> ")"
    ELiteral _ (LNum (NI n)) -> show n
    ELiteral _ (LNum (NF f)) -> show f
    ELambda _ params body -> "(λ " <> print params <> " " <> print body <> ")"
    EAnn _ b v -> "(: " <> print b <> print v <> ")"
    ENil _ -> "nil"
