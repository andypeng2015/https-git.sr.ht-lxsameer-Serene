{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Evaluation where

import Serene.Result
import Prelude hiding (Type, print)


-- newtype Evaluation e v = Evaluation {evaluate :: ResultT (ReaderT e IO) v}
-- newtype EvaluationT m v e = EvaluationT {evaluate :: ResultT (ReaderT e m) v}

-- instance (Functor m) => Functor (EvaluationT m v) where
--   fmap f (EvaluationT r) = EvaluationT $ fmap f r

-- instance (Monad m) => Applicative (EvaluationT m v) where
--   pure = EvaluationT . ok
--   ev1 <*> ev2 = EvaluationT $ evaluate ev1 <*> evaluate ev2

-- instance (Monad m) => Monad (EvaluationT m v) where
--   return = pure
--   (EvaluationT r) >>= f =
--     EvaluationT $
--       r >>= (evaluate . f)

-- instance MonadTrans (EvaluationT m) where
--   lift ma = do
--     a <- ma
--     (EvaluationT . return) a

-- instance (Monad m) => MonadResult ResultT (EvaluationT e m) where
--   ok = return
--   failure m err msg = EvaluationT $ failure m err msg

-------------------------------------------------------------------------------
--- Helpers
-------------------------------------------------------------------------------

-- failWithTypeMismatch :: (Printable a) => Metadata -> a -> a -> Result b
-- failWithTypeMismatch m expected got =
--   failure m TypeMismatch $
--     "Expected: " <> (toText . print) expected <> ", got: " <> (toText . print) got

-- doubleQuote :: Text -> Text
-- doubleQuote x = "\"" <> x <> "\""

-- -- This Function is in charge of expanding the environment
-- -- with the given bindings. Based on the pattern of each
-- -- binding it will decide whether to evaluate the argument
-- -- or not.
-- expandEnv :: Env -> [(Expr, Expr)] -> Result Env
-- expandEnv env [] = ok env
-- expandEnv env ((param, v) : rest) =
--   case param of
--     EAtom m (Atom name) -> do
--       -- Evaluate the arguments
--       (env', arg) <- eval env v
--       expandEnv (define env' name arg) rest
--     EQuote m (EAtom _ (Atom name)) -> expandEnv (define env name $ VQuote m v) rest
--     _otherwise -> todo (metadata param) $ "Make pattern matching possible for " <> show param

-- -------------------------------------------------------------------------------
-- --- Main evaluation logic
-- -------------------------------------------------------------------------------

-- eval :: Env -> Expr -> Result (Env, Value)
-- eval env (EAtom m (Atom sym)) = case lookup env sym of
--   Nothing -> failure m Can'tResolveSymbol sym
--   Just v -> ok (env, v)
-- eval env (EQuote m expr) = ok (env, VQuote m expr)
-- eval env (EString m str) = ok (env, VString m $ Str str)
-- eval env (EList m elements) =
--   case first elements of
--     Nothing -> ok (env, VNil m)
--     Just first_ -> do
--       (env', val) <- eval env first_
--       let rest_ = rest elements
--       case val of
--         VFn _ (Fn env'' params body) -> do
--           case compare (length params) (length rest_) of
--             LT ->
--               -- Must check the body for a function as a return value
--               -- and check the combined arity of both function with the
--               -- number of arguments
--               todo m "Check the function arity for LE case"
--             EQ -> do
--               let bindings = zip params rest_
--               -- Populate the env for body
--               defSiteEnv <- expandEnv env'' bindings
--               -- execute the body
--               eval defSiteEnv body
--             GT ->
--               -- Must curry the function and return a new function
--               -- with the remaining parameters
--               todo m "Curry the function"
--         VBuiltinFn m' (BuiltinFn _ f) -> f m' env' rest_
--         _anyOtherValue -> failure m Can'tCall $ toText $ print val
--   where
--     rest :: [a] -> [a]
--     rest [] = []
--     rest (_ : xs) = xs

--     first :: [a] -> Maybe a
--     first [] = Nothing
--     first (x : _) = Just x

-- evalValue :: Env -> Value -> Result (Env, Value)
-- evalValue env (VQuote _ expr) = eval env expr
-- evalValue env v = ok (env, v)

-- {- | Evaluates all the expressions using the given environment
-- and flatten the result.
-- -}
-- mapEval :: Env -> [Expr] -> Result (Env, [Value])
-- mapEval env = foldlM evalMany (env, [])
--   where
--     evalMany :: (Env, [Value]) -> Expr -> Result (Env, [Value])
--     evalMany (env', values) expr = do
--       (env'', v) <- eval env' expr
--       ok (env'', values ++ [v])

-- mapEvalV :: Env -> [Value] -> Result (Env, [Value])
-- mapEvalV env = foldlM evalMany (env, [])
--   where
--     evalMany :: (Env, [Value]) -> Value -> Result (Env, [Value])
--     evalMany (env', values) x = do
--       (env'', v) <- evalValue env' x
--       ok (env'', values ++ [v])
