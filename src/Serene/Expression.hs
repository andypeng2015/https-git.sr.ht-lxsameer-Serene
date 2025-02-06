{-# LANGUAGE DataKinds #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2024,
License     :  GPL-3.0-only (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Expression where

import Control.Monad
import Data.Map qualified as M
import Serene.Errors
import Serene.Metadata
import Text.Show qualified
import Prelude hiding (absurd, print)


-------------------------------------------------------------------------------
--- Result Helpers
-------------------------------------------------------------------------------

failWithTypeMismatch :: Type' -> Type' -> Result a
failWithTypeMismatch expected got =
  failure TypeMismatch $
    "Expected: " <> typeName expected <> "got: " <> typeName got


-------------------------------------------------------------------------------
--- Metadata helpers
-------------------------------------------------------------------------------

getMetadata :: Expr -> Metadata
getMetadata (Symbol m _) = m
getMetadata (Str m _) = m
-- getMetadata (Pi m _) = m
-- getMetadata (Sigma m _) = m
getMetadata (Fn m _ _ _) = m
getMetadata (Type m _) = m
getMetadata (App m _ _) = m
getMetadata (Sort m _) = m
-- getMetadata (Let m _ _) = m
getMetadata (Thunk m _ _) = m
getMetadata (Nil m) = m
getMetadata (Closure m _ _ _ _) = m
getMetadata (CurriedClosure m _ _ _ _) = m
getMetadata (Builtin m _ _ _) = m


-------------------------------------------------------------------------------
--- Context and environment
-------------------------------------------------------------------------------

class Context c e where
  lookup :: (Context c e) => c -> Text -> Maybe e
  define :: (Context c e) => c -> Text -> e -> c


data Environment a = Env
  { nsName :: !Text,
    parent :: !(Maybe (Environment a)),
    symTable :: !(M.Map Text a),
    imports :: !(M.Map Text (Environment a))
  }
  deriving stock (Eq, Show)


mkEmptyEnv :: Text -> Maybe Env -> Env
mkEmptyEnv ns parent_ =
  Env
    { nsName = ns,
      parent = parent_,
      symTable = M.empty,
      imports = M.empty
    }


type Env = Environment Expr


instance Context Env Expr where
  lookup :: Env -> Text -> Maybe Expr
  lookup (Env {parent = Nothing, symTable = st}) sym = M.lookup sym st
  lookup (Env {parent = Just p, symTable = st}) sym = case M.lookup sym st of
    Nothing -> lookup p sym
    e -> e


  define :: Env -> Text -> Expr -> Env
  define env@(Env {symTable = st}) sym e = env {symTable = M.insert sym e st}


-------------------------------------------------------------------------------
--- Types and type checker
-------------------------------------------------------------------------------

data Type'
  = U' !Int
  | Sort' !Int
  | String'
  | Symbol'
  | Fn' ![Type'] !Type'
  | -- | Pi' !Type' !Type'
    -- | Sigma' !Type' !Type'
    Thunk' !Type'
  | Nil'
  | Unknown'
  deriving stock (Eq, Show)


typeName :: Type' -> Text
typeName (U' level) = "Universe " <> show level
typeName (Sort' level) = "Sort " <> show level
typeName Unknown' = "Unknown"
typeName String' = "String"
typeName Symbol' = "Symbol"
typeName Nil' = "Nil"
-- typeName (Pi' t r) = "∏(" <> typeName t <> ", " <> typeName r <> ")"
-- typeName (Sigma' t r) = "∑(" <> typeName t <> ", " <> typeName r <> ")"
typeName (Thunk' t) = "Thunk (" <> typeName t <> ")"
typeName (Fn' xs r) = "(->" <> foldl' reducer " " xs <> typeName r <> ")"
  where
    reducer acc x = acc <> typeName x


class Typeable' a where
  getTypeOf :: Env -> a -> Result Type'


-- This is totally wrong, but for now i need it to do the rest
instance Typeable' Type' where
  getTypeOf _ (U' i) = ok $ U' (i + 1)
  getTypeOf _ _ = ok $ U' 1


typeOf :: (Typeable' t) => Env -> t -> Result Type'
typeOf = getTypeOf


-------------------------------------------------------------------------------
--- Expressions and Values
-------------------------------------------------------------------------------
data BuiltinFn = BuiltinFn !Text !(Env -> [Expr] -> Result (Env, Expr))


instance Show BuiltinFn where
  show :: BuiltinFn -> String
  show (BuiltinFn name _) = toString name


data Expr
  = Str !Metadata !Text
  | Symbol !Metadata !Text
  | Fn !Metadata !Type' ![Expr] !Expr
  | CurriedClosure !Metadata !Env !Type' ![Expr] !Expr
  | Closure !Metadata !Env !Type' ![Expr] !Expr
  | App !Metadata !Expr ![Expr]
  | -- | Let !Metadata !Expr !Expr
    -- | Pi !Metadata !Type' !Type'
    -- | Sigma !Metadata !Type' !Type'
    Type !Metadata !Type'
  | Sort !Metadata !Int
  | Thunk !Metadata !Env !Expr
  | Nil !Metadata
  | Builtin !Metadata !Type' !BuiltinFn ![Expr]
  deriving stock (Show)


instance Typeable' Expr where
  -- typeOf env (Pi _ a b) = ok $ Pi' (typeOf env a) (typeOf env b)
  getTypeOf _ (Type _ t) = ok t
  getTypeOf env (Symbol _ name) =
    case lookup env name of
      Nothing -> failure Can'tResolveSymbol name
      Just (x :: Expr) -> typeOf env x
  getTypeOf _ (Fn _ t _ _) = ok t
  getTypeOf _ (CurriedClosure _ _ t _ _) = ok t
  getTypeOf _ (Closure _ _ t _ _) = ok t
  getTypeOf env (App _ f _) = typeOf env f
  --  getTypeOf env (Let _ _ body) = typeOf env body -- TODO: Expand the env here
  getTypeOf env (Thunk _ _ x) = fmap Thunk' (typeOf env x)
  getTypeOf _ (Nil _) = ok Nil'
  getTypeOf _ (Str _ _) = ok String'
  getTypeOf _ (Sort _ i) = ok $ Sort' i
  getTypeOf _ (Builtin _ t _ _) = ok t


-------------------------------------------------------------------------------
--- Type cheker
-------------------------------------------------------------------------------
typeCheck :: Env -> Expr -> Result Type'
typeCheck = typeOf


-------------------------------------------------------------------------------
--- Evaluation
-------------------------------------------------------------------------------

{- | Curry the given closure. This function assumes that the passing expression
IS a `Closure` and already type checked. And the number of `args` is less
than number of parameters of the `Closure`
-}
curryClosure ::
  Env ->
  -- Closure
  Expr ->
  -- Arguments
  [Expr] ->
  Result (Env, Expr)
curryClosure env (Closure m env' (Fn' ts t) params body) args =
  ok
    ( env,
      CurriedClosure
        m
        env'
        (Fn' (drop (length args) ts) t)
        (drop (length args) params)
        (App m body (drop (length params) args))
    )
curryClosure _ _ _ = absurd


{- | This functions assumes that the number of parameters in the input closure
matches exactly with the number of arguments. And the closure and arguments
are well typed.
-}
applyClosure :: Env -> Expr -> [Expr] -> Result (Env, Expr)
applyClosure callsiteEnv (Closure _ env' (Fn' ts t) params body) args = do
  -- TODO: make sure to type check here
  appliedEnv <- foldM reducer env' $ zip params args
  eval appliedEnv body
  where
    reducer :: Env -> (Expr, Expr) -> Result Env
    reducer acc (param, arg) = do
      case param of
        Symbol m' symName ->
          ok $ define acc symName $ Thunk m' callsiteEnv arg
        _anyOtherExpr -> failure NotImplemented "none symbol args"
applyClosure _ _ _ = absurd


eval :: Env -> Expr -> Result (Env, Expr)
eval env (Symbol _ name) =
  case lookup env name of
    Just x -> eval env x
    Nothing -> failure Can'tResolveSymbol name
-- TODO: Should we merge env and env' here?
-- TODO: Typecheck
eval env expr@(Fn m t params body) = do
  ty <- typeCheck env expr
  ok (env, Closure m env ty params body)
eval env (App _ f args) = do
  (newenv, vf) <- eval env f
  case vf of
    cl@(Closure _ _ _ params _) ->
      case compare (length args) (length params) of
        LT -> curryClosure newenv cl args
        EQ -> applyClosure newenv cl args
        GT -> absurd
    e -> do
      ty <- typeOf env e
      failure Can'tCall $ "Can't call a value of type '" <> typeName ty <> "'"
-- eval env (Let _ expr body) = do
--   vexpr <- eval env expr
--   eval (define env var vexpr) body
eval _ (Thunk _ env' x) = eval env' x
eval _ (Sort {}) = failure NotImplemented "Sort"
eval env (Builtin _ _ (BuiltinFn _ f) xs) =
  -- TODO: type check
  f env xs
eval env expr = ok (env, expr)


print :: Expr -> Text
print (Str _ t) = "\"" <> t <> "\""
print (Symbol _ name) = name
print (Fn _ t args body) = printFunction t args body
print (CurriedClosure _ _ t args body) = printFunction t args body
print (Closure _ _ t args body) = printFunction t args body
print (App _ f args) = "(" <> print f <> ")"
print (Type _ t) = typeName t
print (Sort _ t) = "<Sort " <> show t <> ">"
print (Thunk _ _ expr) = "<Thunk " <> print expr <> ">"
print (Nil _) = "nil"
print (Builtin _ t (BuiltinFn name _) args) =
  "("
    <> name
    <> " "
    <> typeName t
    <> " "
    <> foldl' reducer " " args
    <> ")"
  where
    reducer acc x = acc <> print x


printFunction :: Type' -> [Expr] -> Expr -> Text
printFunction t args body = "(λ " <> typeName t <> " [" <> foldl' reducer " " args <> "] " <> print body
  where
    reducer acc x = acc <> print x
