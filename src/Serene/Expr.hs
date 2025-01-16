{-# LANGUAGE DataKinds #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE TemplateHaskell #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2024,
License     :  GPL-3.0-only (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Expr where

import Control.Lens hiding (Context, List)
import Data.List (foldl)
import Data.Map qualified as M
import Data.Text (null)
import Prelude hiding (null, print)


{- | # Expression
Expression provides the basic building block for the interpreter.
The aim is to keep it as simple as possible and leave whatever we
can to be defined in Serene itself.
-}
data Symbol
  = Symbol
      -- Namespace
      !(Maybe Text)
      -- Symbol itself
      !Text
  deriving stock (Eq, Ord, Show)


data Number
  = I1 !Bool
  | I64 !Int64
  | F64 !Float
  deriving stock (Eq, Ord, Show)


data Expression ann
  = Sym !ann !Symbol
  | Str !ann !Text
  | Num !ann !Number
  | Keyword !ann !Text
  | Quote !ann !(Expression ann)
  | List !ann ![Expression ann]
  | Err !ann !Text
  | Nil !ann
  | -- TODO: Make def a function
    Def !ann !Symbol !(Expression ann)
  | Fn !ann !(Expression ann) !(Expression ann)
  deriving stock (Eq, Ord, Show)


type Expr = Expression Metadata


{- | # Metadata
We use Location and Metadata to keep extra info about each node
in the AST.
-}
data Location
  = At
      -- start Location
      !Int
      -- Length
      !Int
  deriving stock (Eq, Ord, Show)


data Metadata = Metadata
  { loc :: !Location,
    path :: !(Maybe Metadata),
    ns :: !Text
  }
  deriving stock (Eq, Ord, Show)


$(makeLenses ''Metadata)


metadataAt :: Text -> Int -> Int -> Metadata
metadataAt ns pos len = Metadata {loc = At pos len, path = Nothing, ns = ns}


class Context ctx where
  lookup :: ctx -> Expr -> Maybe Expr
  define :: ctx -> Text -> Expr -> ctx


data Env = Env
  { name :: !Text,
    level :: !Int,
    parent :: !(Maybe Env),
    root :: !(Maybe Env),
    symTable :: !(M.Map Text Expr),
    imports :: !(M.Map Text Env)
  }
  deriving stock (Eq, Ord, Show)


$(makeLenses ''Env)


instance Context Env where
  -- NS local symbol lookup in a root env
  lookup Env {parent = Nothing, symTable = symT} (Sym _ (Symbol Nothing name)) =
    M.lookup name symT
  -- NS local symbol lookup in a child env
  lookup Env {parent = Just p, symTable = symT} sym@(Sym _ (Symbol Nothing name)) =
    case M.lookup name symT of
      Nothing -> lookup p sym
      Just x -> Just x
  -- Fully qualified symbol lookup in a root env
  lookup Env {parent = Nothing, imports = imports} (Sym m (Symbol (Just ns) name)) =
    case M.lookup ns imports of
      Nothing -> Just $ Err m $ "Can't find the namespace \"" <> ns <> "\". Did you forget to require it."
      Just env' -> lookup env' (Sym m (Symbol Nothing name))
  -- Fully qualified symbol lookup in a child env
  lookup Env {parent = Just p, symTable = symT} sym@(Sym _ (Symbol (Just ns) name)) =
    case M.lookup (ns <> "/" <> name) symT of
      -- Note: This algorithm allows shadowing imported symbols in inner environments.
      Nothing -> lookup p sym
      Just x -> Just x
  -- Lookup of anything beside symbol is an error
  lookup _ e@(Err {}) = Just e
  lookup _ expr = Just $ Err (getMetadata expr) "Can't lookup anything beside a symbol."


  define env name expr = env {symTable = M.insert name expr $ symTable env}


eval :: (Context ctx) => ctx -> Expr -> (ctx, Expr)
eval env s@(Sym m sym) =
  ( env,
    case lookup env s of
      Nothing -> Err m $ "Can't find a binding for \"" <> print s <> "\"."
      Just x -> x
  )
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
print (List _ exprs) = "(" <> foldl printElems "" exprs <> ")"
  where
    printElems acc x
      | null acc = print x
      | otherwise = acc <> " " <> print x
print (Err _ e) = "(error \"" <> e <> "\")"
print (Nil _) = "nil"
print (Fn {}) = "(λ at ...)"
print (Def {}) = "(def )"


-- getType :: Env -> Expr -> Text

call :: (Context ctx) => ctx -> Metadata -> Expr -> (ctx, Expr)
call env callsite fn@(Fn m args body) = (env, Err callsite "can't call yet")
call env callsite (Err m msg) = (env, Err callsite msg)
call env callsite expr =
  ( env,
    Err callsite $
      "Can't call an expression of type \""
        <> "getType expr"
        <> "\" for \""
        <> print expr
        <> "\""
  )


getMetadata :: Expr -> Metadata
getMetadata (Sym m _) = m
getMetadata (Str m _) = m
getMetadata (Num m _) = m
getMetadata (Keyword m _) = m
getMetadata (Quote m _) = m
getMetadata (List m _) = m
getMetadata (Err m _) = m
getMetadata (Nil m) = m
getMetadata (Fn m _ _) = m
getMetadata (Def m _ _) = m
