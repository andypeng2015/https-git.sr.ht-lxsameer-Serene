{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2026,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.HighLevel.Elab where

import Serene.Core
import Serene.CoreTT qualified as CoreTT
import Serene.HighLevel.Expression


type Elaboration = Result [CoreTT.Term]


parseIndex :: Metadata -> Text -> Result Int
parseIndex m t =
  maybe
    (failure m TypeMismatch $ "Expected a de Bruijn index integer, got: " <> t)
    ok
    (readMaybe $ toString t)


parseNaturalIndex :: Metadata -> Integer -> Result Int
parseNaturalIndex m n
  | n < 0 = failure m TypeMismatch $ "Expected a non-negative integer index, got: " <> show n
  | n > toInteger (maxBound @Int) = failure m TypeMismatch $ "Index is too large: " <> show n
  | otherwise = ok (fromInteger n)


elaborateUniverseLevel :: Expr -> Result Int
elaborateUniverseLevel expr = case expr of
  EAtom m (Atom lvlTxt) -> parseIndex m lvlTxt
  ELiteral m (LNum (NI n)) -> parseNaturalIndex m n
  _otherwise -> failure (metadata expr) TypeMismatch "Universe level should be an integer"


elaborateExpr :: Expr -> Result CoreTT.Term
elaborateExpr expr =
  case expr of
    EAtom m (Atom "U") -> ok $ CoreTT.Universe m 0
    EAtom m (Atom idxTxt) -> CoreTT.Var m <$> parseIndex m idxTxt
    ELiteral m (LNum (NI n)) -> CoreTT.Var m <$> parseNaturalIndex m n
    EApp m (EAtom _ (Atom ":")) [tm, ty] -> CoreTT.Ann m <$> elaborateExpr tm <*> elaborateExpr ty
    EApp m (EAtom _ (Atom "l")) [body] -> CoreTT.Lam m <$> elaborateExpr body
    EApp m (EAtom _ (Atom "pi")) [a, b] -> CoreTT.Pi m <$> elaborateExpr a <*> elaborateExpr b
    EApp m (EAtom _ (Atom "sigma")) [a, b] -> CoreTT.Sigma m <$> elaborateExpr a <*> elaborateExpr b
    EApp m (EAtom _ (Atom "pair")) [x, y] -> CoreTT.Pair m <$> elaborateExpr x <*> elaborateExpr y
    EApp m (EAtom _ (Atom "fst")) [p] -> CoreTT.Fst m <$> elaborateExpr p
    EApp m (EAtom _ (Atom "snd")) [p] -> CoreTT.Snd m <$> elaborateExpr p
    EApp m (EAtom _ (Atom "U")) [level] -> CoreTT.Universe m <$> elaborateUniverseLevel level
    EApp m f [x] -> CoreTT.App m <$> elaborateExpr f <*> elaborateExpr x
    EApp m _ xs ->
      failure m ArityMismatch $ "CoreTT application expects exactly 1 argument, got: " <> show (length xs)
    _otherwise ->
      failure (metadata expr) NotImplemented "Unsupported high-level Serene form for CoreTT elaboration"

-- elaborate :: Env -> Expr -> Elaboration
-- elaborate env = \case
