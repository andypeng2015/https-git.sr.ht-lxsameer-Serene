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


data Type'
  = U
  | BoundSymbol' !Type'
  | UnboundSymbol'
  | Keyword'
  | Number'
  | String'
  | Fn' !Type' !Type'
  | Expr' !Type'
  | Cons' !Type' !Type'
  | Nil'
  | Error'
  deriving stock (Eq, Show)


typeName :: Type' -> Text
typeName U = "Universe"
typeName (BoundSymbol' t) = "(BoundSymbol to \"" <> typeName t <> "\")"
typeName UnboundSymbol' = "UnboundSymbol"
typeName String' = "String"
typeName (Fn' a b) = "(" <> typeName a <> " -> " <> typeName b <> ")"
typeName (Expr' t) = "(Expression of type \"" <> typeName t <> "\")"
typeName (Cons' t g) = "(Cons of type \"" <> typeName t <> ", \"" <> typeName g <> "\")"
typeName Nil' = "Nil"
typeName Error' = "Error"
typeName Keyword' = "Keyword"
typeName Number' = "Number"


{- | # Expression
Expression provides the basic building block for the interpreter.
The aim is to keep it as simple as possible and leave whatever we
can to be defined in Serene itself.
-}
data Number
  = I1 !Bool
  | I64 !Int64
  | F64 !Float
  deriving stock (Eq, Show)


data Expression ann
  = Symbol
      !ann
      -- Namespace
      !(Maybe Text)
      -- Symbol name
      !Text
  | Str !ann !Text
  | Num !ann !Number
  | Keyword !ann !Text
  | Quote !ann !(Expression ann)
  | List !ann ![Expression ann]
  | Err !ann !Text
  | Nil !ann
  | Declare !ann !(Expression ann) !(Expression ann)
  | Define !ann !(Expression ann) !(Expression ann)
  | Fn !ann !(Expression ann) !(Expression ann)
  | Type !ann !Type'
  deriving stock (Eq, Show)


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
  deriving stock (Eq, Show)


data Metadata = Metadata
  { loc :: !Location,
    path :: !(Maybe Metadata),
    ns :: !Text
  }
  deriving stock (Eq, Show)


$(makeLenses ''Metadata)


metadataAt :: Text -> Int -> Int -> Metadata
metadataAt ns pos len = Metadata {loc = At pos len, path = Nothing, ns = ns}


class Context ctx where
  name :: ctx -> Text
  lookupNS :: ctx -> Text -> Maybe ctx
  lookup :: ctx -> Expr -> Maybe Expr
  lookupType :: ctx -> Text -> Maybe Type'
  declare :: ctx -> Text -> Type' -> ctx
  define :: ctx -> Text -> Expr -> ctx


data Env = Env
  { nsName :: !Text,
    level :: !Int,
    parent :: !(Maybe Env),
    root :: !(Maybe Env),
    symTable :: !(M.Map Text Expr),
    typeTable :: !(M.Map Text Type'),
    imports :: !(M.Map Text Env)
  }
  deriving stock (Eq, Show)


$(makeLenses ''Env)


instance Context Env where
  name = nsName


  lookupNS Env {imports = im} n = M.lookup n im


  -- NS local symbol lookup in a root env
  lookup Env {parent = Nothing, symTable = symT} (Symbol _ Nothing n) =
    M.lookup n symT
  -- NS local symbol lookup in a child env
  lookup Env {parent = Just p, symTable = symT} sym@(Symbol _ Nothing n) =
    M.lookup n symT <|> lookup p sym
  -- Fully qualified symbol lookup in a root env
  lookup Env {parent = Nothing, imports = imports} (Symbol m (Just ns) n) =
    case M.lookup ns imports of
      Nothing -> Just $ Err m $ "Can't find the namespace \"" <> ns <> "\". Did you forget to require it."
      Just env' -> lookup env' (Symbol m Nothing n)
  -- Fully qualified symbol lookup in a child env
  lookup Env {parent = Just p, symTable = symT} sym@(Symbol _ (Just ns) n) =
    -- Note: This algorithm allows shadowing imported symbols in inner environments.
    M.lookup (ns <> "/" <> n) symT <|> lookup p sym
  -- Lookup of anything beside symbol is an error
  lookup _ e@(Err {}) = Just e
  lookup _ expr = Just $ Err (getMetadata expr) "Can't lookup anything beside a symbol."


  lookupType Env {typeTable = tt, parent = Nothing} n = M.lookup n tt
  lookupType Env {typeTable = tt, parent = Just p} n = M.lookup n tt <|> lookupType p n


  declare env n type' = env {typeTable = M.insert n type' $ typeTable env}
  define env n expr = env {symTable = M.insert n expr $ symTable env}


eval :: (Context ctx) => ctx -> Expr -> (ctx, Expr)
eval env s@(Symbol m _ _) = (env, fromMaybe err $ lookup env s)
  where
    err = Err m $ "Can't find a binding for \"" <> print s <> "\"."
eval env (List m []) = (env, Err m "Can't call an empty list.")
eval env (List m (x : _)) = call env' m fn
  where
    f = eval env x
    env' = fst f
    fn = snd f
eval env (Declare _ (Symbol m' (Just _) _) _) = (env, Err m' "Can't declare a symbol from other namespaces.")
eval env (Declare _ s@(Symbol _ Nothing name) t) =
  let (env', v) = eval env t
   in case v of
        Type _ type_ -> (declare env' name type_, s)
        _anyOtherExpr -> (env', Err (getMetadata t) "Express is a type or does not evaluate to a type")
eval env (Define _ sym@(Symbol _ Nothing n) expr) = (def, sym)
  where
    def = define env n expr
eval env expr = (env, expr)


print :: Expr -> Text
print (Symbol _ Nothing s) = s
print (Symbol _ (Just ns) s) = ns <> "/" <> s
print (Str _ s) = "\"" <> s <> "\""
print (Num _ (I1 True)) = "0b1"
print (Num _ (I1 False)) = "0b0"
print (Num _ (I64 n)) = show n
print (Num _ (F64 n)) = show n
print (Keyword _ k) = ":" <> k
print (Quote _ expr) = "(quote " <> print expr <> ")"
print (List _ exprs) = "(" <> foldl' printElems "" exprs <> ")"
  where
    printElems acc x
      | null acc = print x
      | otherwise = acc <> " " <> print x
print (Err _ e) = "(error \"" <> e <> "\")"
print (Nil _) = "nil"
print (Fn {}) = "(λ at ...)"
print (Define {}) = "(define )"
print (Declare {}) = "(declare )"
print (Type _ t) = "<Type " <> typeName t <> ">"


-- getType :: Env -> Expr -> Text

call :: (Context ctx) => ctx -> Metadata -> Expr -> (ctx, Expr)
call env callsite (Fn m args body) = (env, Err callsite "can't call yet")
call env callsite (Err _ msg) = (env, Err callsite msg)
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
getMetadata (Symbol m _ _) = m
getMetadata (Str m _) = m
getMetadata (Num m _) = m
getMetadata (Keyword m _) = m
getMetadata (Quote m _) = m
getMetadata (List m _) = m
getMetadata (Err m _) = m
getMetadata (Nil m) = m
getMetadata (Fn m _ _) = m
getMetadata (Declare m _ _) = m
getMetadata (Define m _ _) = m
getMetadata (Type m _) = m


getType :: (Context ctx) => ctx -> Expr -> Type'
getType env (Symbol _ Nothing n) = maybe UnboundSymbol' BoundSymbol' $ lookupType env n
getType env (Symbol m (Just ns) n)
  | ns == name env = getType env (Symbol m Nothing n)
  | otherwise =
      case lookupNS env ns of
        Nothing -> Error'
        Just env' -> getType env' (Symbol m Nothing n)
getType _ (Str {}) = String'
getType env (Quote _ expr) = Expr' $ getType env expr
getType _ (List _ []) = Cons' Nil' Nil'
getType env (List m (x : xs)) = Cons' (getType env x) (getType env $ List m xs)
getType _ (Err _ _) = Error'
getType _ (Nil _) = Nil'
getType env (Declare _ _ expr) = Fn' (Expr' targetType) UnboundSymbol'
  where
    targetType = getType env expr
getType env (Define _ _ expr) = Fn' (Expr' targetType) $ BoundSymbol' targetType
  where
    targetType = getType env expr
getType env (Fn _ a b) = Fn' (getType env a) (getType env b)
getType _ (Type {}) = U
getType _ (Keyword {}) = Keyword'
getType _ (Num {}) = Number'

-- typeCheck :: (Context ctx) => ctx -> Expr -> (ctx, Expr)
-- typeCheck env s@(Symbol m ns name) =
--   let v = eval env s
--    in _

-- defineFn :: (Context ctx) => ctx -> Type' -> Metadata -> Expr -> Expr -> (ctx, Expr)
-- defineFn env (Fn' _ r) m arg body =
--   let t' = getType env body
--    in if r == t'
--         then (env, Fn m arg body)
--         else (env, Err m "The return types don't match. \nExpected: " <> typeName r <> "\ngot: " <> typeName t')
-- defineFn env _ m _ _ = (env, Err m "foo")
