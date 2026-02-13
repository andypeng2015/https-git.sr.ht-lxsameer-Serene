{-# LANGUAGE DeriveAnyClass #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2026,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.ULC.Expression where

import Data.List qualified as L
import Serene.Core
import Prelude hiding (print)


type Symbol = Text


data Env
  = Env
  { bindings :: [(Symbol, Value)],
    depth :: Int
  }
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


instance Semigroup Env where
  Env {bindings = b1, depth = d1} <> Env {bindings = b2, depth = d2} = Env {bindings = b1 <> b2, depth = d1 + d2}


expand :: Env -> Symbol -> Value -> Env
expand (Env {bindings, depth}) sym v =
  Env
    { bindings = [(sym, v)] <> bindings,
      depth = depth + 1
    }


lookup :: Env -> Symbol -> Maybe Value
lookup (Env {bindings = bs}) sym = L.lookup sym bs


instance Monoid Env where
  mempty = Env {bindings = [], depth = 0}


instance HasNamespace Env where
  getNamespaceName _ = "serene.ulc"


data Expr
  = EAtom Metadata Symbol
  | ELambda Metadata Symbol Expr
  | EApp Metadata Expr Expr
  | ENil Metadata
  | EDef Metadata Symbol Expr
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


data Value
  = Closure Metadata Env Symbol Expr
  | Nil Metadata
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


class (Show a) => Printable a where
  print :: a -> Text


instance Printable Expr where
  print (EAtom _ s) = s
  print (ELambda _ arg body) = "(λ" <> arg <> ". " <> print body <> ")"
  print (EApp _ f param) = "(" <> print f <> " " <> print param <> ")"
  print (ENil _) = "nil"
  print (EDef _ sym expr) = "(def " <> sym <> " " <> print expr <> ")"


instance Printable [Expr] where
  print [] = ""
  print (e : es) = print e <> "\n" <> print es


instance Printable Value where
  print (Closure _ e s expr) = "(closure: var " <> s <> "| depth " <> (show . depth) e <> " " <> print expr <> ")"
  print (Nil _) = "nil"


instance Printable [Value] where
  print [] = ""
  print (v : vs) = print v <> "\n" <> print vs


eval :: Env -> Expr -> Result (Env, Value)
eval env (EAtom m sym) = case lookup env sym of
  Nothing -> failure m Can'tResolveSymbol sym
  Just x -> ok (env, x)
eval env (EDef m name expr) = do
  (env', v) <- eval env expr
  ok (expand env' name v, Nil m)
eval env (ELambda m s expr) = ok (env, Closure m env s expr)
eval env (ENil m) = ok (env, Nil m)
eval env (EApp m f arg) = do
  (env', f') <- eval env f
  case f' of
    Closure _ callsiteEnv sym body -> do
      (_, arg') <- eval env' arg
      eval (expand callsiteEnv sym arg') body
    _otherwise -> failure m Can'tCall "Can't call anything beside functions"


mapEval :: Env -> [Expr] -> Result (Env, [Value])
mapEval env = foldlM evalMany (env, [])
  where
    evalMany :: (Env, [Value]) -> Expr -> Result (Env, [Value])
    evalMany (env', values) expr = do
      (env'', v) <- eval env' expr
      ok (env'', values ++ [v])
