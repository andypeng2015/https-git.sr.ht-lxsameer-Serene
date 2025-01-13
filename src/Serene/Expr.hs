{-# LANGUAGE DataKinds #-}
{-# LANGUAGE GADTs #-}

-- |
-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-3.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  alpha
-- Portability :  portable
module Serene.Expr where

import Data.Map qualified as M
import Prelude hiding (print, null)
import Data.List (foldl)
import Data.Text (null)

data Location
  = At
      -- start Location
      Int
      -- Length
      Int
  deriving stock (Eq, Ord, Show)


data Metadata =
  Metadata
  { loc :: !Location,
    path :: !(Maybe Metadata)
  }
  deriving stock (Eq, Ord, Show)

at :: Int -> Int -> Metadata
at pos len = Metadata { loc = At pos len, path = Nothing }

class Context ctx where
  lookup :: ctx -> Symbol -> Maybe Expr
  define :: ctx -> Text -> Expr -> ctx

data Env = Env
  { parent :: !(Maybe Env),
    symTable :: !(M.Map Text Expr)
  }
  deriving stock (Eq, Ord, Show)

instance Context Env where
  lookup Env{ parent = Nothing, symTable = symT } (Symbol Nothing name) = M.lookup name symT
  lookup Env{ parent = Just p, symTable = symT } sym@(Symbol Nothing name) =
    case M.lookup name symT of
      Nothing -> lookup p sym
      Just x -> Just x

  lookup Env{ parent = Nothing, symTable = symT } (Symbol (Just ns) name) =
    M.lookup (ns <> "/" <> name) symT
  lookup Env{ parent = Just p, symTable = symT } sym@(Symbol (Just ns) name) =
   case M.lookup (ns <> "/" <> name) symT of
     Nothing -> lookup p sym
     Just x -> Just x

  define env name expr =
    Env
    { parent = parent env,
      symTable = M.insert name expr $ symTable env
    }

data Symbol
  = Symbol
      -- Namespace
      !(Maybe Text)
      -- Symbol itself
      Text
  deriving stock (Eq, Ord, Show)

data Number
  = I1 Bool
  | I64 Int64
  | F64 Float
  deriving stock (Eq, Ord, Show)

data Expression ann
  = Sym ann !Symbol
  | Str !ann !Text
  | Num !ann !Number
  | Keyword !ann !Text
  | Quote !ann !(Expression ann)
  | List !ann ![Expression ann]
  | Err !ann !Text
  | Nil !ann
  --TODO: Make def a function
  | Def !ann !Symbol !(Expression ann)
  | Fn !ann !(Expression ann) !(Expression ann)
  deriving stock (Eq, Ord, Show)

type Expr = Expression Metadata

eval :: (Context ctx) => ctx -> Expr -> (ctx, Expr)
eval env s@(Sym m sym) = (env,
  case lookup env sym of
    Nothing -> Err m $ "Can't find a binding for \"" <> print s <> "\"."
    Just x -> x)

eval env (Def m sym@(Symbol Nothing n) expr) = (def, Sym m sym)
  where
    def = define env n expr

eval env (List m []) = (env, Err m "Can't call an empty list.")
eval env (List m (x : _)) = call env' m fn
  where
    f = eval env x
    env' = fst f
    fn = snd f
eval env expr = (env, expr)

print :: Expr -> Text
print (Sym _ (Symbol Nothing s)) = s
print (Sym _ (Symbol (Just ns) s)) = ns <> "/" <> s
print (Str _ s) = "\"" <> s <> "\""
print (Num _ (I1 True)) = "0b1"
print (Num _ (I1 False)) = "0b0"
print (Num _ (I64 n)) = show n
print (Num _ (F64 n)) = show n
print (Keyword _ k) = ":" <> k
print (Quote _ expr) = "(quote " <> print expr <> ")"
print (List _ exprs) = "(" <> foldl printElems "" exprs  <> ")"
  where
    printElems acc x
      | null acc = print x
      | otherwise = acc <> " " <> print x

print (Err _ e) = "(error \"" <> e <> "\")"
print (Nil _) = "nil"
print (Def _ _ _) = "(def )"


-- getType :: Env -> Expr -> Text



call :: (Context ctx) => ctx -> Metadata -> Expr -> (ctx, Expr)
call env callsite fn@(Fn m args body) = (env, Err callsite "can't call yet")
call env callsite (Err m msg) = (env, Err callsite msg)
call env callsite expr = (env, Err callsite $ "Can't call an expression of type \""
      <> "getType expr"
      <> "\" for \""
      <> print expr
      <> "\"")
