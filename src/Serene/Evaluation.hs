{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2024,
License     :  GPL-3.0-only (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Evaluation where

import Data.Foldable (foldlM)
import Serene.Errors
import Serene.Expression
import Serene.Metadata
import Prelude hiding (Type, lookup, print)


-------------------------------------------------------------------------------
--- Helpers
-------------------------------------------------------------------------------

failWithTypeMismatch :: (Print a) => Metadata -> a -> a -> Result b
failWithTypeMismatch m expected got =
  failure m TypeMismatch $
    "Expected: " <> (toText . print) expected <> ", got: " <> (toText . print) got


doubleQuote :: Text -> Text
doubleQuote x = "\"" <> x <> "\""


expandEnv :: Env -> [(Expr, Value)] -> Result Env
expandEnv env [] = ok env
expandEnv env ((param, v) : rest) =
  case param of
    EAtom m (Atom name) -> expandEnv (define env name v) rest
    _otherwise -> todo (metadata param) $ "Make pattern matching possible for " <> show param


-------------------------------------------------------------------------------
--- Main evaluation logic
-------------------------------------------------------------------------------

eval :: Env -> Expr -> Result (Env, Value)
eval env (EAtom m (Atom sym)) = case lookup env sym of
  Nothing -> failure m Can'tResolveSymbol sym
  Just v -> ok (env, v)
eval env (EQuote m expr) = ok (env, VQuote m expr)
eval env (EString m str) = ok (env, VString m $ Str str)
eval env (EList m elements) =
  case first elements of
    Nothing -> ok (env, VNil m)
    Just first_ -> do
      (env', val) <- eval env first_
      let rest_ = rest elements
      case val of
        VFn _ env'' (Fn params body) -> do
          case compare (length params) (length rest_) of
            LT ->
              -- Must check the body for a function as a return value
              -- and check the combined arity of both function with the
              -- number of arguments
              todo m "Check the function arity for LE case"
            EQ -> do
              -- Evaluate the arguments
              (_, args) <- foldlM evalMany (env', []) rest_
              let bindings = zip params args
              -- Populate the env for body
              defSiteEnv <- expandEnv env'' bindings
              -- execute the body
              eval defSiteEnv body
            GT ->
              -- Must curry the function and return a new function
              -- with the remaining parameters
              todo m "Curry the function"
        VBuiltinFn m' (BuiltinFn _ f) -> do
          (env'', args) <- foldlM evalMany (env', []) rest_
          f m' env'' args
        _ -> failure m Can'tCall $ toText $ print val
  where
    rest :: [a] -> [a]
    rest [] = []
    rest (_ : xs) = xs

    first :: [a] -> Maybe a
    first [] = Nothing
    first (x : _) = Just x

    evalMany :: (Env, [Value]) -> Expr -> Result (Env, [Value])
    evalMany (env, values) expr = do
      (env', v) <- eval env expr
      ok (env', values ++ [v])
