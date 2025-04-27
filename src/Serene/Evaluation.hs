{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2024,
License     :  GPL-3.0-only (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Evaluation where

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


eval :: Env -> Expr -> Result (Env, Value)
eval env (EAtom m (Atom sym)) = case lookup env sym of
  Nothing -> failure m Can'tResolveSymbol sym
  Just v -> ok (env, v)
eval env (EQuote m expr) = ok (env, VQuote m expr)
eval env (EString m str) = ok (env, VString m $ Str str)
eval env (EList m [first_, rest_]) = do
  (env', val) <- eval env first_
  case val of
    VFn _ env'' (Fn (EAtom _ (Atom ident)) body) -> do
      (_, arg) <- eval env' rest_
      let defSiteEnv = define env'' ident arg
      eval defSiteEnv body
    VBuiltinFn m' (BuiltinFn _ f) -> do
      (env'', arg) <- eval env' rest_
      f m' env'' arg
    _ -> failure m Can'tCall $ toText $ print val
