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
module Serene.Expression where

import Control.Monad
import Data.Map qualified as M
import Serene.Errors
import Serene.Metadata
import Text.Show qualified
import Prelude hiding (absurd, print, universe)


-------------------------------------------------------------------------------
--- Result Helpers
-------------------------------------------------------------------------------

failWithTypeMismatch :: Metadata -> Type' -> Type' -> Result a
failWithTypeMismatch m expected got =
  failure m TypeMismatch $
    "Expected: " <> typeName expected <> ", got: " <> typeName got


doubleQuote :: Text -> Text
doubleQuote x = "\"" <> x <> "\""


-------------------------------------------------------------------------------
--- Context and environment
-------------------------------------------------------------------------------
type Identifier = Text


class Context c e where
  lookup :: (Context c e) => c -> Identifier -> Maybe e
  define :: (Context c e) => c -> Identifier -> e -> c


data Environment a = Env
  { nsName :: !Identifier,
    parent :: !(Maybe (Environment a)),
    symTable :: !(M.Map Identifier a),
    imports :: !(M.Map Identifier (Environment a))
  }
  deriving stock (Eq, Show)


mkEmptyEnv :: Identifier -> Maybe Env -> Env
mkEmptyEnv ns parent_ =
  Env
    { nsName = ns,
      parent = parent_,
      symTable = M.empty,
      imports = M.empty
    }


type Env = Environment Expr


instance Context Env Expr where
  lookup :: Env -> Identifier -> Maybe Expr
  lookup (Env {parent = Nothing, symTable = st}) sym = M.lookup sym st
  lookup (Env {parent = Just p, symTable = st}) sym = case M.lookup sym st of
    Nothing -> lookup p sym
    e -> e


  define :: Env -> Identifier -> Expr -> Env
  define env@(Env {symTable = st}) sym e = env {symTable = M.insert sym e st}


-- instance Context Env (Environment Expr) where
--   lookup :: Env -> Text -> Maybe Expr
--   lookup (Env {parent = Nothing, symTable = st}) sym = M.lookup sym st
--   lookup (Env {parent = Just p, symTable = st}) sym = case M.lookup sym st of
--     Nothing -> lookup p sym
--     e -> e

--   define :: Env -> Text -> Expr -> Env
--   define env@(Env {symTable = st}) sym e = env {symTable = M.insert sym e st}

-------------------------------------------------------------------------------
--- Types and type checker
-------------------------------------------------------------------------------

-- Universe levels
newtype Level = Level Int
  deriving stock (Show, Eq, Ord, Generic)
  deriving anyclass (NFData)


data Type'
  = U' !Level
  | String'
  | Symbol'
  | Pi' ![Type'] !Type'
  | Sigma' !Type' !Type'
  | GADT' ![Type']
  | Thunk' !Type'
  | Form'
  | Unknown'
  -- \| Nil'
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


universe :: Int -> Type'
universe i = U' $ Level i


typeName :: Type' -> Text
typeName (U' level) = "Universe " <> show level
typeName Unknown' = "Unknown"
typeName String' = "String"
typeName Symbol' = "Symbol"
-- typeName Nil' = "Nil"
typeName (Pi' ts r) = "∏(" <> foldl' reducer " " ts <> ", " <> typeName r <> ")"
  where
    reducer acc x = acc <> typeName x
typeName (Sigma' t r) = "∑(" <> typeName t <> ", " <> typeName r <> ")"
typeName (Thunk' t) = "Thunk (" <> typeName t <> ")"
typeName (GADT' ts) = "GADT (" <> foldl' reducer " " ts <> ")"
  where
    reducer acc x = acc <> typeName x

-- typeName (Fn' xs r) = "(->" <> foldl' reducer " " xs <> typeName r <> ")"
--   where
--     reducer acc x = acc <> typeName x
typeName Form' = "Form"


class Typeable' a where
  getTypeOf :: Env -> a -> Result Type'


-- This is totally wrong, but for now i need it to do the rest
instance Typeable' Type' where
  getTypeOf _ (U' (Level i)) = ok $ universe (i + 1)
  getTypeOf _ _ = ok $ universe 0


typeOf :: (Typeable' t) => Env -> t -> Result Type'
typeOf = getTypeOf


-------------------------------------------------------------------------------
--- Annotation and Metadata helpers
-------------------------------------------------------------------------------

data Annotation = Ann !Type' !Metadata
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


getMetadata :: Expr -> Metadata
getMetadata (NoDef (Ann _ m)) = m
getMetadata (Symbol (Ann _ m) _) = m
getMetadata (Str (Ann _ m) _) = m
-- getMetadata (Pi m _) = m
-- getMetadata (Sigma m _) = m
getMetadata (Fn (Ann _ m) _ _ _) = m
getMetadata (Type (Ann _ m) _) = m
getMetadata (App (Ann _ m) _ _) = m
-- getMetadata (Sort (Ann _ m) _) = m
-- getMetadata (Let m _ _) = m
getMetadata (Thunk (Ann _ m) _ _) = m
-- getMetadata (Nil (Ann _ m)) = m
getMetadata (Closure (Ann _ m) _ _ _ _) = m
getMetadata (CurriedClosure (Ann _ m) _ _ _ _) = m
getMetadata (Builtin (Ann _ m) _ _ _) = m


getAnnotation :: Expr -> Annotation
getAnnotation (NoDef m) = m
getAnnotation (Symbol m _) = m
getAnnotation (Str m _) = m
-- getAnnotation (Pi m _) = m
-- getAnnotation (Sigma m _) = m
getAnnotation (Fn m _ _ _) = m
getAnnotation (Type m _) = m
getAnnotation (App m _ _) = m
-- getAnnotation (Sort m _) = m
-- getAnnotation (Let m _ _) = m
getAnnotation (Thunk m _ _) = m
-- getAnnotation (Nil m) = m
getAnnotation (Closure m _ _ _ _) = m
getAnnotation (CurriedClosure m _ _ _ _) = m
getAnnotation (Builtin m _ _ _) = m


-------------------------------------------------------------------------------
--- Expressions and Values
-------------------------------------------------------------------------------
type BuiltinFunction = Metadata -> Env -> [Expr] -> Result (Env, Expr)
data BuiltinFn = BuiltinFn !Identifier !BuiltinFunction


instance Show BuiltinFn where
  show :: BuiltinFn -> String
  show (BuiltinFn name _) = toString name


data Expr
  = NoDef !Annotation
  | Str !Annotation !Identifier
  | Symbol !Annotation !Identifier
  | Fn !Annotation !Type' ![Expr] !Expr
  | CurriedClosure !Annotation !Env !Type' ![Expr] !Expr
  | Closure !Annotation !Env !Type' ![Expr] !Expr
  | App !Annotation !Expr ![Expr]
  | -- | Let !Metadata !Expr !Expr
    -- | Pi !Metadata !Type' !Type'
    -- | Sigma !Metadata !Type' !Type'
    Type !Annotation !Type'
  | Thunk !Annotation !Env !Expr
  | -- | Nil !Annotation
    Builtin !Annotation !Type' !BuiltinFn ![Expr]
  deriving stock (Show, Generic)


instance Typeable' Expr where
  -- typeOf env (Pi _ a b) = ok $ Pi' (typeOf env a) (typeOf env b)
  getTypeOf _ (Type _ t) = ok t
  getTypeOf env (Symbol (Ann _ m) name) =
    case lookup env name of
      Nothing -> failure m Can'tResolveSymbol name
      Just (x :: Expr) -> typeOf env x
  getTypeOf _ (Fn _ t _ _) = ok t
  getTypeOf _ (CurriedClosure _ _ t _ _) = ok t
  getTypeOf _ (Closure _ _ t _ _) = ok t
  getTypeOf env (App _ f _) = typeOf env f
  --  getTypeOf env (Let _ _ body) = typeOf env body -- TODO: Expand the env here
  getTypeOf env (Thunk _ _ x) = fmap Thunk' (typeOf env x)
  -- getTypeOf _ (Nil _) = ok Nil'
  getTypeOf _ (Str _ _) = ok String'
  -- getTypeOf _ (Sort _ i) = ok $ Sort' i
  getTypeOf _ (Builtin _ t _ _) = ok t
  getTypeOf _ (NoDef (Ann t _)) = ok t


refineExprType :: Type' -> Expr -> Expr
refineExprType t (NoDef (Ann _ m)) = NoDef $ Ann t m
refineExprType t (Str (Ann _ m) s) = Str (Ann t m) s
refineExprType t (Symbol (Ann _ m) name) = Symbol (Ann t m) name
refineExprType t (Fn (Ann _ m) ty args body) = Fn (Ann t m) ty args body
refineExprType t (Closure (Ann _ m) env ty args body) = Closure (Ann t m) env ty args body
refineExprType t (App (Ann _ m) f args) = App (Ann t m) f args
refineExprType t (Type (Ann _ m) ty) = Type (Ann t m) ty
-- refineExprType t (Sort (Ann _ m) l) = Sort (Ann t m) l
refineExprType t (Thunk (Ann _ m) env expr) =
  Thunk
    (Ann t m)
    env
    expr
-- refineExprType t (Nil (Ann _ m)) = Nil (Ann t m)
refineExprType t (CurriedClosure (Ann _ m) env ty args body) =
  CurriedClosure
    (Ann t m)
    env
    ty
    args
    body
refineExprType t (Builtin (Ann _ m) ty builtin args) =
  Builtin (Ann t m) ty builtin args


-------------------------------------------------------------------------------
--- Type checker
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
curryClosure env (Closure m env' (Pi' ts t) params body) args = do
  (_, evaledArgs) <- mapEval env args
  ok
    ( env,
      CurriedClosure
        m
        env'
        (Pi' (drop (length evaledArgs) ts) t)
        (drop (length evaledArgs) params)
        (App m body (drop (length params) evaledArgs))
    )
curryClosure _ e _ = absurd (getMetadata e)


{- | This functions assumes that the number of parameters in the input closure
matches exactly with the number of arguments. And the closure and arguments
are well typed.
-}
applyClosure :: Env -> Expr -> [Expr] -> Result (Env, Expr)
applyClosure callsiteEnv (Closure _ env' (Pi' _ _) params body) args = do
  -- TODO: make sure to type check here
  (callsiteEnv', evaledArgs) <- mapEval callsiteEnv args
  appliedEnv <- foldM reducer env' $ zip params evaledArgs
  eval appliedEnv body
  where
    reducer :: Env -> (Expr, Expr) -> Result Env
    reducer acc (param, arg) = do
      case param of
        Symbol m' symName ->
          ok $ define acc symName $ Thunk m' callsiteEnv arg
        e -> failure (getMetadata e) NotImplemented "none symbol args"
applyClosure _ e _ = absurd $ getMetadata e


eval :: Env -> Expr -> Result (Env, Expr)
eval env (Symbol (Ann _ m) name) =
  case lookup env name of
    Just x -> eval env x
    Nothing -> failure m Can'tResolveSymbol name
-- TODO: Should we merge env and env' here?
-- TODO: Typecheck
eval env expr@(Fn m _ params body) = do
  ty <- typeCheck env expr
  ok (env, Closure m env ty params body)
eval env (App (Ann _ m) f args) = do
  (newenv, vf) <- eval env f
  case vf of
    cl@(Closure _ _ _ params _) ->
      case compare (length args) (length params) of
        LT -> curryClosure newenv cl args
        EQ -> applyClosure newenv cl args
        GT -> absurd m
    e -> do
      ty <- typeOf env e
      failure (getMetadata e) Can'tCall $
        "Can't call a value of type " <> (doubleQuote . typeName) ty
-- eval env (Let _ expr body) = do
--   vexpr <- eval env expr
--   eval (define env var vexpr) body
eval _ (Thunk _ env' x) = eval env' x
eval env (Builtin (Ann _ m) _ (BuiltinFn _ f) xs) =
  -- TODO: type check
  f m env xs
eval env expr = ok (env, expr)


mapEval :: Env -> [Expr] -> Result (Env, [Expr])
mapEval env xs = foldl' reducer (ok (env, [])) xs
  where
    reducer :: Result (Env, [Expr]) -> Expr -> Result (Env, [Expr])
    reducer acc x = do
      (env', arr) <- acc
      (env'', res) <- eval env' x
      ok (env'', (arr ++ [res]))


print :: Expr -> Text
print (NoDef (Ann t _)) = "Expected an expression of type " <> (doubleQuote . typeName) t
print (Str _ t) = "\"" <> t <> "\""
print (Symbol _ name) = name
print (Fn _ t args body) = printFunction t args body
print (CurriedClosure _ _ t args body) = printFunction t args body
print (Closure _ _ t args body) = printFunction t args body
print (App _ f args) = "(" <> foldl' reducer " " (f : args) <> ")"
  where
    reducer acc x = acc <> print x
print (Type _ t) = ":t " <> typeName t
print (Thunk _ _ expr) = "<Thunk " <> print expr <> ">"
-- print (Nil _) = "nil"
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
