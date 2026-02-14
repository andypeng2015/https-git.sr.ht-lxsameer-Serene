{-# LANGUAGE DeriveAnyClass #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2026,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.CoreTT.Expression (
  Printable (..),
  Term (..),
  Value (..),
  Neutral (..),
  Env,
  emptyEnv,
  eval,
  infer,
  check,
  normalize,
) where

import Serene.Core
import Prelude hiding (print)


class (Show a) => Printable a where
  print :: a -> Text


data Term
  = Var Metadata Int
  | Ann Metadata Term Term
  | App Metadata Term Term
  | Lam Metadata Term
  | Pi Metadata Term Term
  | Sigma Metadata Term Term
  | Pair Metadata Term Term
  | Fst Metadata Term
  | Snd Metadata Term
  | Universe Metadata Int
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


instance HasMetadata Term where
  metadata = \case
    Var m _ -> m
    Ann m _ _ -> m
    App m _ _ -> m
    Lam m _ -> m
    Pi m _ _ -> m
    Sigma m _ _ -> m
    Pair m _ _ -> m
    Fst m _ -> m
    Snd m _ -> m
    Universe m _ -> m


instance Printable Term where
  print = \case
    Var _ i -> "(var " <> show i <> ")"
    Ann _ t ty -> "(ann " <> print t <> " " <> print ty <> ")"
    App _ f x -> "(" <> print f <> " " <> print x <> ")"
    Lam _ b -> "(lam " <> print b <> ")"
    Pi _ a b -> "(pi " <> print a <> " " <> print b <> ")"
    Sigma _ a b -> "(sigma " <> print a <> " " <> print b <> ")"
    Pair _ x y -> "(pair " <> print x <> " " <> print y <> ")"
    Fst _ p -> "(fst " <> print p <> ")"
    Snd _ p -> "(snd " <> print p <> ")"
    Universe _ n -> "(U " <> show n <> ")"


instance Printable [Term] where
  print [] = ""
  print (x : xs) = print x <> "\n" <> print xs


data Closure = Closure Env Term
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


data Neutral
  = NVar Metadata Int
  | NApp Metadata Neutral Value
  | NFst Metadata Neutral
  | NSnd Metadata Neutral
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


instance HasMetadata Neutral where
  metadata = \case
    NVar m _ -> m
    NApp m _ _ -> m
    NFst m _ -> m
    NSnd m _ -> m


instance Printable Neutral where
  print = \case
    NVar _ i -> "(nvar " <> show i <> ")"
    NApp _ n v -> "(napp " <> print n <> " " <> print v <> ")"
    NFst _ n -> "(nfst " <> print n <> ")"
    NSnd _ n -> "(nsnd " <> print n <> ")"


data Value
  = VNeutral Metadata Neutral
  | VLam Metadata Closure
  | VPi Metadata Value Closure
  | VSigma Metadata Value Closure
  | VPair Metadata Value Value
  | VUniverse Metadata Int
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


instance HasMetadata Value where
  metadata = \case
    VNeutral m _ -> m
    VLam m _ -> m
    VPi m _ _ -> m
    VSigma m _ _ -> m
    VPair m _ _ -> m
    VUniverse m _ -> m


instance Printable Value where
  print = \case
    VNeutral _ n -> print n
    VLam _ _ -> "<closure>"
    VPi _ a _ -> "(Π _ : " <> print a <> ". <closure>)"
    VSigma _ a _ -> "(Σ _ : " <> print a <> ". <closure>)"
    VPair _ x y -> "(" <> print x <> ", " <> print y <> ")"
    VUniverse _ n -> "(U " <> show n <> ")"


instance Printable [Value] where
  print [] = ""
  print (x : xs) = print x <> "\n" <> print xs


data Env = Env
  { valueEnv :: [Value],
    typeCtx :: [Value]
  }
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


instance HasMetadata Env where
  metadata _ = absurdMetadata


emptyEnv :: Env
emptyEnv = Env [] []


instance HasNamespace Env where
  getNamespaceName _ = "serene.corett"


envLevel :: Env -> Int
envLevel Env {typeCtx} = length typeCtx


lookupIx :: [a] -> Int -> Maybe a
lookupIx xs i
  | i < 0 = Nothing
  | otherwise = go xs i
  where
    go [] _ = Nothing
    go (y : _) 0 = Just y
    go (_ : ys) n = go ys (n - 1)


mkVar :: Metadata -> Int -> Value
mkVar m i = VNeutral m (NVar m i)


bindVar :: Env -> Value -> Env
bindVar env@Env {valueEnv, typeCtx} ty =
  let x = mkVar (metadata ty) (envLevel env)
   in Env {valueEnv = x : valueEnv, typeCtx = ty : typeCtx}


lookupValue :: Metadata -> Env -> Int -> Result Value
lookupValue m Env {valueEnv} i =
  maybe
    (failure m Can'tResolveSymbol $ "Unbound de Bruijn index: " <> show i)
    ok
    (lookupIx valueEnv i)


lookupType :: Metadata -> Env -> Int -> Result Value
lookupType m Env {typeCtx} i =
  maybe
    (failure m Can'tResolveSymbol $ "Unbound type index: " <> show i)
    ok
    (lookupIx typeCtx i)


instantiate :: Closure -> Value -> Result Value
instantiate (Closure env body) arg = eval env {valueEnv = arg : valueEnv env} body


vApp :: Metadata -> Value -> Value -> Result Value
vApp _ (VLam _ clo) x = instantiate clo x
vApp m (VNeutral _ n) x = ok $ VNeutral m (NApp m n x)
vApp m _ _ = failure m Can'tCall "Trying to apply a non-function value"


vFst :: Metadata -> Value -> Result Value
vFst _ (VPair _ x _) = ok x
vFst m (VNeutral _ n) = ok $ VNeutral m (NFst m n)
vFst m _ = failure m TypeMismatch "Trying to project fst from a non-pair"


vSnd :: Metadata -> Value -> Result Value
vSnd _ (VPair _ _ y) = ok y
vSnd m (VNeutral _ n) = ok $ VNeutral m (NSnd m n)
vSnd m _ = failure m TypeMismatch "Trying to project snd from a non-pair"


eval :: Env -> Term -> Result Value
eval env = \case
  Var m i -> lookupValue m env i
  Ann _ t _ -> eval env t
  App m f x -> do
    f' <- eval env f
    x' <- eval env x
    vApp m f' x'
  Lam m body -> ok $ VLam m (Closure env body)
  Pi m a b -> do
    a' <- eval env a
    ok $ VPi m a' (Closure env b)
  Sigma m a b -> do
    a' <- eval env a
    ok $ VSigma m a' (Closure env b)
  Pair m x y -> VPair m <$> eval env x <*> eval env y
  Fst m p -> eval env p >>= vFst m
  Snd m p -> eval env p >>= vSnd m
  Universe m n -> ok $ VUniverse m n


quoteNeutral :: Int -> Neutral -> Result Term
quoteNeutral lvl = \case
  NVar m k -> ok $ Var m (lvl - k - 1)
  NApp m n x -> App m <$> quoteNeutral lvl n <*> quote lvl x
  NFst m n -> Fst m <$> quoteNeutral lvl n
  NSnd m n -> Snd m <$> quoteNeutral lvl n


quote :: Int -> Value -> Result Term
quote lvl = \case
  VNeutral _ n -> quoteNeutral lvl n
  VLam m clo -> do
    let x = mkVar m lvl
    body <- instantiate clo x >>= quote (lvl + 1)
    ok $ Lam m body
  VPi m a clo -> do
    a' <- quote lvl a
    let x = mkVar m lvl
    b' <- instantiate clo x >>= quote (lvl + 1)
    ok $ Pi m a' b'
  VSigma m a clo -> do
    a' <- quote lvl a
    let x = mkVar m lvl
    b' <- instantiate clo x >>= quote (lvl + 1)
    ok $ Sigma m a' b'
  VPair m x y -> Pair m <$> quote lvl x <*> quote lvl y
  VUniverse m n -> ok $ Universe m n


conv :: Env -> Value -> Value -> Result Bool
conv env x y = do
  x' <- quote (envLevel env) x
  y' <- quote (envLevel env) y
  ok $ x' == y'


expectUniverse :: Metadata -> Value -> Result Int
expectUniverse m = \case
  VUniverse _ n -> ok n
  _ -> failure m TypeMismatch "Expected a universe"


infer :: Env -> Term -> Result Value
infer env tm =
  case tm of
    Var m i -> lookupType m env i
    Ann m t ty -> do
      _ <- infer env ty >>= expectUniverse m
      tyV <- eval env ty
      check env t tyV
      ok tyV
    App m f x -> do
      fTy <- infer env f
      case fTy of
        VPi _ a clo -> do
          check env x a
          xV <- eval env x
          instantiate clo xV
        _ -> failure m TypeMismatch "Expected Pi type in application"
    Lam m _ -> failure m TypeMismatch "Cannot infer lambda without annotation"
    Pi m a b -> do
      u1 <- infer env a >>= expectUniverse m
      aV <- eval env a
      let env' = bindVar env aV
      u2 <- infer env' b >>= expectUniverse m
      ok $ VUniverse m (max u1 u2)
    Sigma m a b -> do
      u1 <- infer env a >>= expectUniverse m
      aV <- eval env a
      let env' = bindVar env aV
      u2 <- infer env' b >>= expectUniverse m
      ok $ VUniverse m (max u1 u2)
    Pair m _ _ -> failure m TypeMismatch "Cannot infer pair without annotation"
    Fst m p -> do
      pTy <- infer env p
      case pTy of
        VSigma _ a _ -> ok a
        _ -> failure m TypeMismatch "Expected Sigma type in fst projection"
    Snd m p -> do
      pTy <- infer env p
      case pTy of
        VSigma _ _ clo -> do
          pV <- eval env p
          x <- vFst m pV
          instantiate clo x
        _ -> failure m TypeMismatch "Expected Sigma type in snd projection"
    Universe m n -> ok $ VUniverse m (n + 1)


check :: Env -> Term -> Value -> Result ()
check env tm ty =
  case (tm, ty) of
    (Lam m body, VPi _ a clo) -> do
      let env' = bindVar env a
          x = mkVar m (envLevel env)
      bTy <- instantiate clo x
      check env' body bTy
    (Pair _ x y, VSigma _ a clo) -> do
      check env x a
      xV <- eval env x
      bTy <- instantiate clo xV
      check env y bTy
    _ -> do
      inferred <- infer env tm
      isEq <- conv env inferred ty
      if isEq then ok () else failure (metadata tm) TypeMismatch "Type mismatch"


normalize :: Env -> Term -> Result Term
normalize env tm = eval env tm >>= quote (envLevel env)
