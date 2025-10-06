{-# LANGUAGE DataKinds #-}
{-# LANGUAGE ImportQualifiedPost #-}
{-# LANGUAGE StrictData #-}
{-# LANGUAGE TemplateHaskell #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Kernel where

import Data.List qualified as L
import Serene.Metadata
import Serene.Result
import Text.Show qualified
import Prelude hiding (Type, absurd, first, intercalate, print, universe)


type Index = Int
type Level = Int

-- type Env = [Value]

-- type Context = [(Name, Type)]

-- type Type = Value

-- -- data Type
-- --   = TFree Name
-- --   | TFn Type Type
-- --   deriving stock (Show, Eq)

-- data Name
--   = Global Text
--   | Local Index
--   | Quote Index
--   deriving stock (Show, Eq)

-- data ChkTerm -- Down
--   = Inf InfTerm
--   | Lambda Metadata ChkTerm
--   deriving stock (Show)

-- instance HasMetadata ChkTerm where
--   metadata (Inf e) = metadata e
--   metadata (Lambda m _) = m

-- data InfTerm -- Up
--   = Ann Metadata ChkTerm ChkTerm
--   | Star Metadata
--   | Pi Metadata ChkTerm ChkTerm
--   | Bound Metadata Index
--   | Free Metadata Name
--   | App Metadata InfTerm ChkTerm
--   deriving stock (Show)

-- instance HasMetadata InfTerm where
--   metadata (Ann m _ _) = m
--   metadata (Bound m _) = m
--   metadata (Free m _) = m
--   metadata (App m _ _) = m

-- data Neutral
--   = NFree Name
--   | NApp Neutral Value
--   deriving stock (Show)

-- data Value
--   = VLambda Metadata (Value -> Result Value)
--   | VStar Metadata
--   | VPi (Value -> Result Value)
--   | VNeutral Metadata Neutral

-- instance Show Value where
--   show :: Value -> String
--   show (VLambda _ _) = "VLambda"
--   show (VNeutral _ t) = show t

-- vfree :: Metadata -> Name -> Value
-- vfree m n = VNeutral m $ NFree n

-- vapp :: Value -> Value -> Result Value
-- vapp (VLambda _ f) v = f v
-- vapp (VNeutral m n) v = ok $ VNeutral m (NApp n v)

-- evalCheck :: Env -> ChkTerm -> Result Value
-- evalCheck env (Inf t) = evalInf env t
-- evalCheck env (Lambda m chkterm) = ok $ VLambda m (\x -> evalCheck (x : env) chkterm)

-- evalInf :: Env -> InfTerm -> Result Value
-- evalInf env (Ann _ e _) = evalCheck env e
-- evalInf _ (Free m x) = ok $ vfree m x
-- evalInf env (Bound m i) = case env !!? i of
--   Nothing -> failure m Can'tResolveSymbol ""
--   Just x -> ok x
-- evalInf env (App _ f arg) = do
--   f' <- evalInf env f
--   arg' <- evalCheck env arg
--   vapp f' arg'

-- kindCheck :: Metadata -> Context -> Type -> Kind -> Result ()
-- kindCheck m gamma (TFree x) Star =
--   case L.lookup x gamma of
--     Nothing -> failure m Can'tResolveSymbol ""
--     Just (HasKind Star) -> ok ()
--     _otherwise -> $absurd m
-- kindCheck m gamma (TFn k k') Star = do
--   kindCheck m gamma k Star
--   kindCheck m gamma k' Star

-- infType0 :: Context -> InfTerm -> Result Type
-- infType0 = infType 0

-- infType :: Index -> Context -> InfTerm -> Result Type
-- infType i gamma (Ann m e t) = do
--   kindCheck m gamma t Star
--   typeCheck i gamma e t
--   ok t
-- infType _ gamma (Free m x) = case L.lookup x gamma of
--   Nothing -> failure m Can'tResolveSymbol ""
--   Just (HasType t) -> ok t
--   _otherwise -> $absurd m
-- -- We then add `Local i` to the context 0, when checking the body.
-- -- However, because we are turning a bound variable into a free variable, we have
-- -- to perform the corresponding substitution on the body. The type checker will
-- -- never encounter a `Bound` variable
-- infType _ _ (Bound m _) = $absurd m
-- infType i gamma (App m f arg) = do
--   fType <- infType i gamma f
--   case fType of
--     TFn t t' -> do
--       typeCheck i gamma arg t
--       ok t'
--     _otherwise -> failure m MalformedSpecialForm "illegal application"

-- typeCheck :: Index -> Context -> ChkTerm -> Type -> Result ()
-- typeCheck i gamma (Inf e) t = do
--   t' <- infType i gamma e
--   if t /= t'
--     then failure (metadata e) TypeMismatch $ "Expected: " <> show t <> " got: " <> show t'
--     else ok ()
-- typeCheck i gamma (Lambda m e) (TFn t t') =
--   typeCheck (i + 1) ((Local i, HasType t) : gamma) (substCheck 0 (Free m (Local i)) e) t'
-- typeCheck _ _ e _ = failure (metadata e) TypeMismatch ""

-- substInfer :: Int -> InfTerm -> InfTerm -> InfTerm
-- substInfer i r (Ann m e t) = Ann m (substCheck i r e) t
-- substInfer i r (Bound m j) = if i == j then r else Bound m j
-- substInfer _ _ fr@(Free {}) = fr
-- substInfer i r (App m f arg) = App m (substInfer i r f) (substCheck i r arg)

-- substCheck :: Int -> InfTerm -> ChkTerm -> ChkTerm
-- substCheck i r (Inf e) = Inf (substInfer i r e)
-- substCheck i r (Lambda m e) = Lambda m (substCheck (i + 1) r e)

-- quote0 :: Value -> Result ChkTerm
-- quote0 = quote 0

-- quote :: Int -> Value -> Result ChkTerm
-- quote i (VLambda m f) = do
--   appliedF <- f (vfree m (Quote i))
--   appliedFQ <- quote (i + 1) appliedF
--   ok $ Lambda m appliedFQ
-- quote i (VNeutral m n) = do
--   vq <- neutralQuote m i n
--   ok $ Inf vq

-- neutralQuote :: Metadata -> Int -> Neutral -> Result InfTerm
-- neutralQuote m i (NFree x) = ok $ boundfree m i x
-- neutralQuote m i (NApp n v) = do
--   vq <- quote i v
--   fq <- neutralQuote m i n
--   ok $ App m fq vq

-- boundfree :: Metadata -> Int -> Name -> InfTerm
-- boundfree m i (Quote k) = Bound m (i - k - 1)
-- boundfree m _ x = Free m x

-- =========================
-- 1) Index shifting (↑^d_c)
-- =========================
-- shift d c t  == add d to all free indices >= cutoff c
-- - used by substitution to adjust indices when going under binders

-- shift :: Int -> Int -> Term -> Term
-- shift d = go
--   where
--     go c = \case
--       Var _ k
--         | k >= c -> Var (k + d)
--         | otherwise -> Var k
--       Lambda _ body -> Lam (go (c + 1) body)
--       App _ f arg -> App (go c f) (go c arg)

-- -- ==================================
-- -- 2) Capture-avoiding substitution
-- -- ==================================
-- -- subst j s t == replace Var j by term s inside t
-- -- IMPORTANT: when we go under a Lam, we must shift s by +1, and increment j

-- subst :: Int -> Term -> Term -> Term
-- subst j s = go 0
--   where
--     go c = \case
--       Var _ k
--         | k == j + c -> shift c 0 s -- we are at the occurrence to replace
--         | otherwise -> Var k
--       Lambda _ t -> Lam (go (c + 1) t)
--       App _ f arg -> App (go c f) (go c arg)

-- ============================
-- 3) β-reduction (small step)
-- ============================
-- (Lam t) u  -->  shift (-1) 0 (subst 0 (shift 1 0 u) t)

-- isValue :: Term -> Bool
-- isValue (Lambda _ _) = True
-- isValue _ = False

-- step :: Term -> Maybe Term
-- step = \case
--   App (Lambda _ t) body
--     | isValue u ->
--         -- β: substitute u for the top-most bound variable in t
--         Just $ shift (-1) 0 (subst 0 (shift 1 0 u) t)
--   App v u | isValue v -> App v <$> step u
--   App t u -> (\t' -> App t' u) <$> step t
--   Lam t -> Lam <$> step t
--   Var _ -> Nothing

-- -- Multi-step evaluation to WHNF (or NF if you let it run)
-- eval :: T -> T
-- eval t = maybe t eval (step t)

-- ======================================
-- 4) A named syntax for convenience
-- ======================================

-- Named AST (for nicer examples & pretty-printing)
-- data N
--   = NVar String
--   | NLam String N
--   | NApp N N
--   deriving stock (Eq, Show)

-- -- total-ish index (avoid (!!))
-- at :: [a] -> Int -> Maybe a
-- at xs n | n < 0 = Nothing
-- at [] _ = Nothing
-- at (y : _) 0 = Just y
-- at (_ : ys) n = at ys (n - 1)

-- -- toDB: stay pure; use error instead of die
-- toDB :: N -> T
-- toDB = go []
--   where
--     go env = \case
--       NVar x ->
--         case L.elemIndex x env of
--           Just k -> Var k
--           Nothing -> (error . toText) ("unbound variable: " ++ x)
--       NLam x t -> Lam (go (x : env) t)
--       NApp t u -> App (go env t) (go env u)

-- -- fromDB: avoid (!!); use our safe at
-- fromDB :: T -> N
-- fromDB = go names []
--   where
--     names = [[c] | c <- ['a' .. 'z']] ++ ["x" <> show i | i <- [(1 :: Int) ..]]

--     go :: [String] -> [String] -> T -> N
--     go supply env = \case
--       Var k ->
--         case at env k of
--           Just v -> NVar v
--           Nothing -> (error . toText) ("dangling index: " ++ show k)
--       Lam t ->
--         case supply of
--           [] -> error "name supply exhausted"
--           x : rest -> NLam x (go rest (x : env) t)
--       App t u ->
--         NApp (go supply env t) (go supply env u)

-- -- ==========================
-- -- 5) Pretty-print (named)
-- -- ==========================

-- pretty :: N -> String
-- pretty = \case
--   NVar x -> x
--   NLam x t -> "λ" ++ x ++ "." ++ pretty t
--   NApp t u -> "(" ++ pretty t ++ " " ++ pretty u ++ ")"

-- -- ==============
-- -- 6) Examples
-- -- ==============

-- -- id = λx. x
-- nId :: N
-- nId = NLam "x" (NVar "x")

-- -- const = λx. λy. x
-- nConst :: N
-- nConst = NLam "x" (NLam "y" (NVar "x"))

-- -- (λx. x) (λy. y)  ==>  λy. y
-- ex1 :: T
-- ex1 = App (toDB nId) (toDB nId)

-- -- Evaluate and show nicely
-- demo :: IO ()
-- demo = do
--   putStrLn $ "id            : " ++ pretty nId
--   putStrLn $ "const         : " ++ pretty nConst
--   putStrLn $ "ex1 (before)  : " ++ pretty (fromDB ex1)
--   let ex1' = eval ex1
--   putStrLn $ "ex1 (after)   : " ++ pretty (fromDB ex1')
