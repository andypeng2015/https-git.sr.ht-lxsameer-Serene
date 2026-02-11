{-# LANGUAGE DataKinds #-}
{-# LANGUAGE StrictData #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2026,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Kernel where


-- import Serene.Metadata
-- import Serene.Result
-- import Prelude hiding (Type, absurd, first, intercalate, print, universe)

-- type Level = Int

-- -- DB stands for De Bruijn
-- type DBLevel = Int
-- type DBIndex = Int

-- data FreeName =
--   -- Global as in either a builtin keyword or a binding from another namespace
--   Global Text
--   deriving stock (Show, Eq)

-- data Env
--   = Env
--   { bindings :: [Value],
--     types :: [(Name, KType)],
--     depth :: DBLevel
--   }
--   deriving stock (Show, Eq)

-- data KType = U Level | Pi KType KType
--   deriving stock (Show, Eq)

-- data Term
--   = TBound Metadata DBIndex
--   | TAnn Metadata Term KType
--   | TFree Metadata FreeNamee
--   | TApp Metadata Term Term
--   | TLambda Metadata Term
--   deriving stock (Show, Eq)

-- data Neutral = NFree Text | NApp Neutral Value
--   deriving stock (Show, Eq)

-- data Value
--   = VClosure Metadata Env Term
--   | VNeutral Metadata Neutral
--   deriving stock (Show, Eq)

-- deBruijnPrint :: Env -> Term -> Text
-- deBruijnPrint env (TBound _ lvl) = show $ lvl + depth env
-- deBruijnPrint env (TAnn _ term ty) = deBruijnPrint env term <> " : " <> show ty
-- deBruijnPrint _ (TFree _ name) = name
-- deBruijnPrint env (TApp _ term arg) = deBruijnPrint env term <> " " <> deBruijnPrint env arg
-- deBruijnPrint env (TLambda _ term) = "λ " <> deBruijnPrint env term

-- eval :: Env -> Term -> Result (Env, Value)
-- eval env (TBound m lvl) = case bindings env !!? lvl of
--   Nothing -> failure m Can'tResolveSymbol $ "deBruijn Level_" <> show lvl
--   Just x -> ok (env, x)
-- eval env (TAnn _ term ty) = ok $ ({env, })deBruijnPrint env term <> " : " <> show ty
-- eval _ (TFree _ name) = name
-- eval env (TApp _ term arg) = deBruijnPrint env term <> " " <> deBruijnPrint env arg
-- eval env (TLambda _ term) = "λ " <> deBruijnPrint env term
