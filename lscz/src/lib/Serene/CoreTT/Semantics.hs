{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2026,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.CoreTT.Semantics (
  analyzePass,
  printerPass,
  evalPass,
  module Serene.CoreTT.Expression,
) where

import Data.List qualified as L
import Serene.Core
import Serene.CoreTT.Expression
import Serene.Pipeline hiding (printerPass)
import Serene.Reader (Syntax)
import Serene.Reader qualified as R
import Prelude hiding (print)


parseIndex :: Metadata -> Text -> Result Int
parseIndex m t =
  maybe
    (failure m TypeMismatch $ "Expected a de Bruijn index integer, got: " <> t)
    ok
    (readMaybe $ toString t)


syntaxToTerm :: Syntax -> Result Term
syntaxToTerm = \case
  R.Atom m "U" -> ok $ Universe m 0
  R.Atom m txt -> do
    i <- parseIndex m txt
    ok $ Var m i
  R.List m [R.Atom _ ":", t, ty] -> Ann m <$> syntaxToTerm t <*> syntaxToTerm ty
  R.List m [R.Atom _ "l", body] -> Lam m <$> syntaxToTerm body
  R.List m [R.Atom _ "pi", a, b] -> Pi m <$> syntaxToTerm a <*> syntaxToTerm b
  R.List m [R.Atom _ "sigma", a, b] -> Sigma m <$> syntaxToTerm a <*> syntaxToTerm b
  R.List m [R.Atom _ "pair", x, y] -> Pair m <$> syntaxToTerm x <*> syntaxToTerm y
  R.List m [R.Atom _ "fst", p] -> Fst m <$> syntaxToTerm p
  R.List m [R.Atom _ "snd", p] -> Snd m <$> syntaxToTerm p
  R.List m [R.Atom _ "def", R.Atom m' n] -> Var m <$> parseIndex m' n
  R.List m [R.Atom _ "U", R.Atom m' n] -> Universe m <$> parseIndex m' n
  R.List m xs -> do
    ts <- mapM syntaxToTerm xs
    toApp m ts
  stx -> failure (metadata stx) NotImplemented "Unsupported CoreTT syntax"


toApp :: Metadata -> [Term] -> Result Term
toApp m (f : [x]) = ok $ App m f x
toApp m xs = failure m ArityMismatch $ "application expects exactly 2 terms, got: " <> show (L.length xs)


toTerms :: [Syntax] -> Result [Term]
toTerms = mapM syntaxToTerm


analyzePass :: Pass (a, [Syntax]) (a, [Term])
analyzePass = Pass analyze
  where
    analyze (env, stxs) = do
      terms <- toTerms stxs
      ok (env, terms)


printerPass :: (Printable a) => Pass a Text
printerPass = makePass $ \e -> "Repr: \n" <> show e <> "\n\n" <> print e


evalPass :: Pass (Env, [Term]) (Env, [Value])
evalPass = Pass evaluate
  where
    evaluate (env, terms) = foldlM evalOne (env, []) terms
    evalOne (env, values) tm = do
      v <- eval env tm
      ok (env, values ++ [v])
