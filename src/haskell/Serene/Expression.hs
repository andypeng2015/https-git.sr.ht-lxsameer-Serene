{-# LANGUAGE DataKinds #-}
{-# LANGUAGE DeriveAnyClass #-}
{-# LANGUAGE StrictData #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Expression (
  Type (..),
  Value (..),
  Expr (..),
  Atom (..),
  Fn (..),
  BuiltinFn (..),
  Env,
  Print (..),
  Str (..),
  HasType (..),
  mkEmptyEnv,
  mkEnv,
  module Serene.Environment,
) where

import Data.Text (intercalate)
import Serene.Environment
import Serene.Metadata
import Serene.Utils
import Text.Show qualified as S
import Prelude hiding (Type, absurd, intercalate, print, universe)


-------------------------------------------------------------------------------
--- Helpers
-------------------------------------------------------------------------------
type Env = Environment Value


mkEmptyEnv :: Maybe Env -> Env
mkEmptyEnv parent_ = Environment parent_ []


mkEnv :: Maybe Env -> [(Identifier, Value)] -> Env
mkEnv = Environment


failWithTypeMismatch :: (Print a) => Metadata -> a -> a -> Result b
failWithTypeMismatch m expected got =
  failure m TypeMismatch $
    "Expected: " <> (toText . print) expected <> ", got: " <> (toText . print) got


doubleQuote :: Text -> Text
doubleQuote x = "\"" <> x <> "\""


-- TODO: Remove this function in favor of `Patterns`
-- This Function is in charge of expanding the environment
-- with the given bindings. Based on the pattern of each
-- binding it will decide whether to evaluate the argument
-- or not.
expandEnv :: Env -> [(Expr, Expr)] -> Result Env
expandEnv env [] = ok env
expandEnv env ((param, v) : rest) =
  case param of
    EAtom m (Atom name) -> do
      -- Evaluate the arguments
      (env', arg) <- eval env v
      expandEnv (define env' name arg) rest
    EQuote m (EAtom _ (Atom name)) -> expandEnv (define env name $ VQuote m v) rest
    _otherwise -> todo (metadata param) $ "Make pattern matching possible for " <> show param


-------------------------------------------------------------------------------
--- Expressions and Values
-------------------------------------------------------------------------------

-- Why not only Show? I want Show to be for internal use like displaying
-- error messages and such and Print to be Serene specific and the Lisp
-- print
class (Show a) => Print a where
  print :: a -> Str


newtype Atom = Atom Identifier
  deriving stock (Eq, Show, Generic, Ord)
  deriving anyclass (NFData)


instance Print Atom where
  print (Atom t) = Str t


-------------------------------------------------------------------------------
--- Functions
-------------------------------------------------------------------------------
type Evaluation = Result (Env, Value)


data Fn = Fn Env [Expr] Expr
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


instance Print Fn where
  print (Fn _ params body) = "((λ " <> show params <> ") " <> show body <> ")"


-------------------------------------------------------------------------------
--- Strings
-------------------------------------------------------------------------------

-- | Str is just a wrapper around Text but we need it to handle Lisp `print`
newtype Str = Str Text
  deriving stock (Eq, Show, Ord, Generic)
  deriving anyclass (NFData)


instance IsString Str where
  fromString = Str . fromString


instance Semigroup Str where
  Str x <> Str y = Str $ x <> y


instance ToText Str where
  toText (Str t) = t


data Pattern
  = PName Identifier
  | PList [Pattern]
  deriving stock (Eq, Show, Ord, Generic)
  deriving anyclass (NFData)


-- data Induction = Induction Identifier [Pattern] [Constructor]
-- data Constructor = Ctor Identifier Induction [Pattern]

-------------------------------------------------------------------------------
--- Type stuff
-------------------------------------------------------------------------------

data Type
  = TAtom
  | TList
  | TUniverse Natural
  | TString
  | TFn [Type] Type
  | TUnit
  | TQuote
  | TQuasiQuote
  | TVector
  | TConstructor Type
  | TPlaceholder
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


class HasType a where
  typeOf :: a -> Type


instance HasType Type where
  typeOf TAtom = TUniverse 0
  typeOf TList = TUniverse 0
  typeOf (TUniverse n) = TUniverse $ n + 1
  typeOf TString = TUniverse 0
  typeOf (TFn _ _) = TUniverse 0
  typeOf TUnit = TUniverse 0
  typeOf TQuote = TUniverse 0
  typeOf TQuasiQuote = TUniverse 0
  typeOf TVector = TUniverse 0
  typeOf TPlaceholder = TUniverse 0


instance Print Type where
  print TAtom = "Atom"
  print TList = "List"
  print TVector = "Vector"
  print (TUniverse n) = "Universe" <> show n
  print (TFn param ret) = "(-> " <> show param <> " " <> show ret <> ")"
  print TString = "String"
  print TUnit = "Unit"
  print TQuote = "Quote"
  print TQuasiQuote = "QuasiQuote"
  print TPlaceholder = "It's type placeholder. If you're seeing this report it as a bug"


-- typeCheck :: (HasType expected, HasType got) => Env -> expected -> got -> Result ()
-- typeCheck env expected got = do
--   if getType expected == getType got
--     then ok ()
--     else failWithTypeMismatch

-------------------------------------------------------------------------------
--- Expr
-------------------------------------------------------------------------------

data Expr
  = EAtom Metadata Atom
  | EQuote Metadata Expr
  | EQuasiQuote Metadata Expr
  | EList Metadata [Expr]
  | EVector Metadata [Expr]
  | EString Metadata Text
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


instance HasMetadata Expr where
  metadata (EAtom m _) = m
  metadata (EQuote m _) = m
  metadata (EQuasiQuote m _) = m
  metadata (EList m _) = m
  metadata (EString m _) = m
  metadata (EVector m _) = m


instance HasType Expr where
  typeOf (EAtom _ _) = TAtom
  typeOf (EQuote _ _) = TQuote
  typeOf (EQuasiQuote _ _) = TQuote
  typeOf (EList _ _) = TList
  typeOf (EString _ _) = TString
  typeOf (EVector _ _) = TVector


instance Print Expr where
  print (EAtom _ sym) = print sym
  print (EList _ exprs) = Str $ "(" <> intercalate " " (map (strToText . print) exprs) <> ")"
    where
      strToText (Str s) = s
  print (EVector _ exprs) = Str $ "[" <> intercalate " " (map (strToText . print) exprs) <> "]"
    where
      strToText (Str s) = s
  print (EQuote _ e) = "'" <> print e
  print (EQuasiQuote _ e) = "`" <> print e
  print (EString _ content) = "\"" <> Str content <> "\""


data BuiltinFn = BuiltinFn Identifier (Metadata -> Env -> [Expr] -> Result (Env, Value))
  deriving stock (Generic)
  deriving anyclass (NFData)


instance S.Show BuiltinFn where
  show :: BuiltinFn -> String
  show (BuiltinFn name _) = toString name


instance Eq BuiltinFn where
  (BuiltinFn name _) == (BuiltinFn name' _) = name == name'


data Value
  = VAtom Metadata Atom
  | VFn Metadata Fn
  | VBuiltinFn Metadata BuiltinFn
  | VQuote Metadata Expr
  | VType Metadata Type
  | VString Metadata Str
  | VCtor Metadata
  | VNil Metadata
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


instance HasMetadata Value where
  metadata (VAtom m _) = m
  metadata (VFn m _) = m
  metadata (VQuote m _) = m
  metadata (VType m _) = m
  metadata (VBuiltinFn m _) = m
  metadata (VNil m) = m
  metadata (VString m _) = m


instance Print Value where
  print (VAtom _ sym) = print sym
  print (VFn _ fn) = print fn
  print (VQuote _ e) = "'" <> print e
  print (VType _ t) = "'" <> print t
  print (VBuiltinFn _ (BuiltinFn name _)) = Str name
  print (VNil _) = "nil"
  print (VString _ content) = content


instance HasType Value where
  typeOf (VAtom _ _) = TAtom
  typeOf (VQuote _ _) = TQuote
  typeOf (VString _ _) = TString
  typeOf (VNil _) = TUnit
  typeOf (VBuiltinFn _ _) = TPlaceholder
  typeOf (VFn {}) = TPlaceholder
  typeOf (VType _ t) = typeOf t


-------------------------------------------------------------------------------
--- Expr & Value Helpers
-------------------------------------------------------------------------------
defn :: Env -> Metadata -> Identifier -> [Expr] -> Expr -> Evaluation
defn env m name params body = do
  let f = VFn m (Fn env params body)
  ok (define env name f, f)


lambda :: Env -> Metadata -> [Expr] -> Expr -> Evaluation
lambda env m params body = do
  let f = VFn m (Fn env params body)
  ok (env, f)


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
        VFn _ (Fn env'' params body) -> do
          case compare (length params) (length rest_) of
            LT ->
              -- Must check the body for a function as a return value
              -- and check the combined arity of both function with the
              -- number of arguments
              todo m "Check the function arity for LE case"
            EQ -> do
              let bindings = zip params rest_
              -- Populate the env for body
              defSiteEnv <- expandEnv env'' bindings
              -- execute the body
              eval defSiteEnv body
            GT ->
              -- Must curry the function and return a new function
              -- with the remaining parameters
              todo m "Curry the function"
        VBuiltinFn m' (BuiltinFn _ f) -> f m' env' rest_
        _anyOtherValue -> failure m Can'tCall $ toText $ print val
  where
    rest :: [a] -> [a]
    rest [] = []
    rest (_ : xs) = xs

    first :: [a] -> Maybe a
    first [] = Nothing
    first (x : _) = Just x


evalValue :: Env -> Value -> Result (Env, Value)
evalValue env (VQuote _ expr) = eval env expr
evalValue env v = ok (env, v)


{- | Evaluates all the expressions using the given environment
and flatten the result.
-}
mapEval :: Env -> [Expr] -> Result (Env, [Value])
mapEval env = foldlM evalMany (env, [])
  where
    evalMany :: (Env, [Value]) -> Expr -> Result (Env, [Value])
    evalMany (env', values) expr = do
      (env'', v) <- eval env' expr
      ok (env'', values ++ [v])


mapEvalV :: Env -> [Value] -> Result (Env, [Value])
mapEvalV env = foldlM evalMany (env, [])
  where
    evalMany :: (Env, [Value]) -> Value -> Result (Env, [Value])
    evalMany (env', values) x = do
      (env'', v) <- evalValue env' x
      ok (env'', values ++ [v])
