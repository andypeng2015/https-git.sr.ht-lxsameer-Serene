{-# LANGUAGE DeriveAnyClass #-}
{-# LANGUAGE StrictData #-}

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
  ElaboratedProgram (..),
  Env,
  emptyEnv,
  eval,
  infer,
  check,
  normalize,
  elaborate,
  elaborateProgram,
  elaboratePass,
  elaborateAndPrepare,
) where

import Data.Int (Int64)
import Data.List (elemIndex, foldl', lookup)
import Data.Text qualified as T
import Serene.Core
import Serene.Errors (ErrorType (MalformedSpecialForm))
import Serene.Expression qualified as High
import Serene.Pipeline (Pass, PassT (Pass))
import Text.Read (readMaybe)
import Prelude hiding (print)


-- | Types that have a compact textual representation for debugging and logs.
class (Show a) => Printable a where
  -- | Render a value to Serene's textual / s-expression style representation.
  print :: a -> Text


-- | CoreTT syntax in de Bruijn form.
data Term
  = Var Metadata Int
  | TyI64 Metadata
  | TyF64 Metadata
  | TyString Metadata
  | LitI64 Metadata Int64
  | LitF64 Metadata Double
  | LitString Metadata High.Str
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
    TyI64 m -> m
    TyF64 m -> m
    TyString m -> m
    LitI64 m _ -> m
    LitF64 m _ -> m
    LitString m _ -> m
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
    TyI64 _ -> "i64"
    TyF64 _ -> "f64"
    TyString _ -> "Str"
    LitI64 _ n -> show n
    LitF64 _ n -> show n
    LitString _ s -> "\"" <> toText s <> "\""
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


{- | Neutral terms are values that cannot reduce further because they are
blocked on a variable.
-}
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


-- | Semantic values produced by evaluation.
data Value
  = VNeutral Metadata Neutral
  | VTyI64 Metadata
  | VTyF64 Metadata
  | VTyString Metadata
  | VLitI64 Metadata Int64
  | VLitF64 Metadata Double
  | VLitString Metadata High.Str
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
    VTyI64 m -> m
    VTyF64 m -> m
    VTyString m -> m
    VLitI64 m _ -> m
    VLitF64 m _ -> m
    VLitString m _ -> m
    VLam m _ -> m
    VPi m _ _ -> m
    VSigma m _ _ -> m
    VPair m _ _ -> m
    VUniverse m _ -> m


instance Printable Value where
  print = \case
    VNeutral _ n -> print n
    VTyI64 _ -> "i64"
    VTyF64 _ -> "f64"
    VTyString _ -> "Str"
    VLitI64 _ n -> show n
    VLitF64 _ n -> show n
    VLitString _ s -> "\"" <> toText s <> "\""
    VLam _ _ -> "<closure>"
    VPi _ a _ -> "(Π _ : " <> print a <> ". <closure>)"
    VSigma _ a _ -> "(Σ _ : " <> print a <> ". <closure>)"
    VPair _ x y -> "(" <> print x <> ", " <> print y <> ")"
    VUniverse _ n -> "(U " <> show n <> ")"


instance Printable [Value] where
  print [] = ""
  print (x : xs) = print x <> "\n" <> print xs


{- | Runtime/typechecking environment.

* 'valueEnv' is used by evaluation.
* 'typeCtx' is used by inference/checking.
-}
data Env = Env
  { valueEnv :: [Value],
    typeCtx :: [Value]
  }
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


instance HasMetadata Env where
  metadata _ = absurdMetadata


-- | Empty environment with no bound values or types.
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
    go :: [a] -> Int -> Maybe a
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


applyClosure :: Closure -> Value -> Result Value
applyClosure (Closure env body) arg = eval env {valueEnv = arg : valueEnv env} body


vApp :: Metadata -> Value -> Value -> Result Value
vApp _ (VLam _ clo) x = applyClosure clo x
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


-- | Evaluate a CoreTT 'Term' to its semantic 'Value'.
eval :: Env -> Term -> Result Value
eval env = \case
  Var m i -> lookupValue m env i
  TyI64 m -> ok $ VTyI64 m
  TyF64 m -> ok $ VTyF64 m
  TyString m -> ok $ VTyString m
  LitI64 m n -> ok $ VLitI64 m n
  LitF64 m n -> ok $ VLitF64 m n
  LitString m s -> ok $ VLitString m s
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
  VTyI64 m -> ok $ TyI64 m
  VTyF64 m -> ok $ TyF64 m
  VTyString m -> ok $ TyString m
  VLitI64 m n -> ok $ LitI64 m n
  VLitF64 m n -> ok $ LitF64 m n
  VLitString m s -> ok $ LitString m s
  VLam m clo -> do
    let x = mkVar m lvl
    body <- applyClosure clo x >>= quote (lvl + 1)
    ok $ Lam m body
  VPi m a clo -> do
    a' <- quote lvl a
    let x = mkVar m lvl
    b' <- applyClosure clo x >>= quote (lvl + 1)
    ok $ Pi m a' b'
  VSigma m a clo -> do
    a' <- quote lvl a
    let x = mkVar m lvl
    b' <- applyClosure clo x >>= quote (lvl + 1)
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
  _otherwise -> failure m TypeMismatch "Expected a universe"


-- | Infer the type of a CoreTT term.
infer :: Env -> Term -> Result Value
infer env tm =
  case tm of
    Var m i -> lookupType m env i
    TyI64 m -> ok $ VUniverse m 0
    TyF64 m -> ok $ VUniverse m 0
    TyString m -> ok $ VUniverse m 0
    LitI64 m _ -> ok $ VTyI64 m
    LitF64 m _ -> ok $ VTyF64 m
    LitString m _ -> ok $ VTyString m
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
          applyClosure clo xV
        _otherwise -> failure m TypeMismatch "Expected Pi type in application"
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
        _otherwise -> failure m TypeMismatch "Expected Sigma type in fst projection"
    Snd m p -> do
      pTy <- infer env p
      case pTy of
        VSigma _ _ clo -> do
          pV <- eval env p
          x <- vFst m pV
          applyClosure clo x
        _otherwise -> failure m TypeMismatch "Expected Sigma type in snd projection"
    Universe m n -> ok $ VUniverse m (n + 1)


-- | Check that a term has an expected type.
check :: Env -> Term -> Value -> Result ()
check env tm ty =
  case (tm, ty) of
    (Lam m body, VPi _ a clo) -> do
      let env' = bindVar env a
          x = mkVar m (envLevel env)
      bTy <- applyClosure clo x
      check env' body bTy
    (Pair _ x y, VSigma _ a clo) -> do
      check env x a
      xV <- eval env x
      bTy <- applyClosure clo xV
      check env y bTy
    _otherwise -> do
      inferred <- infer env tm
      isEq <- conv env inferred ty
      if isEq then ok () else failure (metadata tm) TypeMismatch "Type mismatch"


-- | Normalize a term by evaluating and then quoting it back to syntax.
normalize :: Env -> Term -> Result Term
normalize env tm = eval env tm >>= quote (envLevel env)


{- | A fully prepared CoreTT artifact that can be consumed by later phases
(e.g. code generation or lowering to a backend IR).

We keep both inferred type and normalized term because downstream passes
typically need both pieces: the type drives code generation decisions while
normalized terms simplify many transformations.
-}
data ElaboratedProgram = ElaboratedProgram
  { rawCoreTerm :: Term,
    inferredType :: Value,
    normalizedCoreTerm :: Term
  }
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


{- | Internal context for elaboration from the surface language.

Why this exists:
The high-level expression language uses symbolic names, while CoreTT uses
de Bruijn indices. During elaboration we need a name context to map binders
to indices and a small global table to inline module-level definitions.
-}
data ElabCtx = ElabCtx
  { boundNames :: [High.Identifier],
    globalTerms :: [(High.Identifier, Term)]
  }


emptyElabCtx :: ElabCtx
emptyElabCtx = ElabCtx [] []


lookupBoundName :: Metadata -> ElabCtx -> High.Identifier -> Result Int
lookupBoundName m ElabCtx {boundNames = names} name =
  maybe
    (failure m Can'tResolveSymbol $ "Unknown variable during elaboration: " <> name)
    ok
    (elemIndex name names)


lookupGlobalTerm :: ElabCtx -> High.Identifier -> Maybe Term
lookupGlobalTerm ElabCtx {globalTerms = globals} name = lookup name globals


bindName :: ElabCtx -> High.Identifier -> ElabCtx
bindName ctx@ElabCtx {boundNames} name = ctx {boundNames = name : boundNames}


bindGlobalTerm :: ElabCtx -> High.Identifier -> Term -> ElabCtx
bindGlobalTerm ctx@ElabCtx {globalTerms} name tm = ctx {globalTerms = (name, tm) : globalTerms}


elaborateParam :: ElabCtx -> Metadata -> High.Expr -> Result High.Identifier
elaborateParam ctx m = \case
  High.EAtom _ (High.Atom name) -> ok name
  High.EAnn _ (High.Atom name) ty -> do
    -- We accept annotated binders and elaborate the annotation so malformed
    -- parameter types are rejected early, even though this stage still lowers
    -- to an unannotated CoreTT lambda term.
    _ <- elaborateWith ctx ty
    ok name
  _otherwise -> failure m MalformedSpecialForm "Lambda parameter must be an atom"


elaborateAnnotation :: ElabCtx -> Metadata -> High.Atom -> High.Expr -> Result Term
elaborateAnnotation ctx m (High.Atom name) ty = do
  tm <- maybe (Var m <$> lookupBoundName m ctx name) ok (lookupGlobalTerm ctx name)
  ty' <- elaborateWith ctx ty
  ok $ Ann m tm ty'


elaborateApp :: ElabCtx -> Metadata -> High.Expr -> [High.Expr] -> Result Term
elaborateApp ctx m f args =
  case (f, args) of
    (High.EAtom _ (High.Atom "Pi"), [a, b]) -> Pi m <$> elaborateWith ctx a <*> elaborateWith ctx b
    (High.EAtom _ (High.Atom "Sigma"), [a, b]) -> Sigma m <$> elaborateWith ctx a <*> elaborateWith ctx b
    (High.EAtom _ (High.Atom "Pair"), [x, y]) -> Pair m <$> elaborateWith ctx x <*> elaborateWith ctx y
    (High.EAtom _ (High.Atom "fst"), [p]) -> Fst m <$> elaborateWith ctx p
    (High.EAtom _ (High.Atom "snd"), [p]) -> Snd m <$> elaborateWith ctx p
    _otherwise -> do
      f' <- elaborateWith ctx f
      args' <- traverse (elaborateWith ctx) args
      pure $ foldl' (App m) f' args'


{- | Elaborate high-level Serene expressions into CoreTT terms.

Examples:

* @\x -> \y -> x y@ becomes
  @Lam (Lam (App (Var 1) (Var 0)))@
* @(: Type Type1)@ becomes
  @Ann (Universe 0) (Universe 1)@

Supported surface constructs (stage-0 subset):

* Variables/atoms -> de Bruijn vars or inlined top-level definitions
* @Type@ / @TypeN@ atoms -> universes
* Lambda (single argument, optionally annotated)
* Application (left-associated)
* Pi/Sigma/Pair/fst/snd as constructor-style applications

Other constructs fail explicitly because CoreTT currently has no direct
equivalent in this bootstrap implementation.
-}
elaborate :: High.Expr -> Result Term
elaborate = elaborateWith emptyElabCtx


elaborateWith :: ElabCtx -> High.Expr -> Result Term
elaborateWith ctx = \case
  High.EAtom m (High.Atom "Type") -> ok $ Universe m 0
  High.EAtom m (High.Atom "i64") -> ok $ TyI64 m
  High.EAtom m (High.Atom "f64") -> ok $ TyF64 m
  High.EAtom m (High.Atom "Str") -> ok $ TyString m
  High.EAtom m (High.Atom name) ->
    case T.stripPrefix "Type" name >>= readMaybe . toString of
      Just n -> ok $ Universe m n
      Nothing ->
        case lookupGlobalTerm ctx name of
          Just tm -> ok tm
          Nothing -> Var m <$> lookupBoundName m ctx name
  High.EApp m f args -> elaborateApp ctx m f args
  High.ELambda m param body -> do
    -- Lambda binders are introduced into elaboration context so occurrences
    -- in the body can be translated to de Bruijn indices.
    name <- elaborateParam ctx m param
    body' <- elaborateWith (bindName ctx name) body
    ok $ Lam m body'
  High.EAnn m atom ty -> elaborateAnnotation ctx m atom ty
  High.ENil m -> failure m MalformedSpecialForm "nil does not have a CoreTT encoding yet"
  High.EQuote m _ -> failure m MalformedSpecialForm "quote is not part of CoreTT"
  High.EDef m _ _ -> failure m MalformedSpecialForm "def requires a module-level elaboration pass"
  High.ELiteral m lit ->
    case lit of
      High.LNum (High.NI n)
        | n < toInteger (minBound :: Int64) || n > toInteger (maxBound :: Int64) ->
            failure m TypeMismatch "Integer literal is out of i64 range"
        | otherwise -> ok $ LitI64 m (fromInteger n)
      High.LNum (High.NF n) -> ok $ LitF64 m n
      High.LStr s -> ok $ LitString m s
      High.LSeq _ -> failure m MalformedSpecialForm "sequence literal elaboration is not implemented in CoreTT yet"


{- | Elaborate a sequence of surface expressions.

Top-level @def@ entries extend the elaboration context for subsequent
expressions and are not emitted as standalone 'ElaboratedProgram' values.
-}
elaborateProgram :: [High.Expr] -> Result [ElaboratedProgram]
elaborateProgram = go emptyElabCtx []
  where
    go _ acc [] = ok $ reverse acc
    go ctx acc (expr : rest) =
      case expr of
        High.EDef _ (High.EAtom _ (High.Atom name)) rhs -> do
          tm <- elaborateWith ctx rhs
          go (bindGlobalTerm ctx name tm) acc rest
        High.EDef m _ _ -> failure m MalformedSpecialForm "def expects an atom as the binding name"
        _otherwise -> do
          program <- elaborateAndPrepareWith ctx expr
          go ctx (program : acc) rest


-- | Pipeline pass that elaborates and prepares high-level expressions.
elaboratePass :: Pass (a, [High.Expr]) (a, [ElaboratedProgram])
elaboratePass = Pass $ \(state, exprs) -> do
  prepared <- elaborateProgram exprs
  ok (state, prepared)


elaborateAndPrepareWith :: ElabCtx -> High.Expr -> Result ElaboratedProgram
elaborateAndPrepareWith ctx expr = do
  core <- elaborateWith ctx expr
  ty <- infer emptyEnv core
  normalized <- normalize emptyEnv core
  ok
    ElaboratedProgram
      { rawCoreTerm = core,
        inferredType = ty,
        normalizedCoreTerm = normalized
      }


{- | End-to-end preparation pass:
  1. Elaborate from high-level syntax into CoreTT
  2. Infer/check the CoreTT type
  3. Normalize the term

This result is a convenient handoff point for code-generation pipelines.
-}
elaborateAndPrepare :: High.Expr -> Result ElaboratedProgram
elaborateAndPrepare = elaborateAndPrepareWith emptyElabCtx
