{-# LANGUAGE DataKinds #-}
{-# LANGUAGE DeriveAnyClass #-}
{-# LANGUAGE ImportQualifiedPost #-}
{-# LANGUAGE StrictData #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Expression where

import Data.List qualified as L
import Data.Text (intercalate)
import Serene.Metadata
import Serene.Result
import Text.Show qualified as S
import Prelude hiding (Type, absurd, first, intercalate, print, universe)


{- $header
Since the only user of the bootstrap version of Serene is only us, we make
some assumptions and limitations. For example:

* Certain functions have fixed aritiy, thus no currying for them
* We make some of the functions that should be builtin, into expression nodes.
This way we can make some shortcuts while keeping the semantics intact.
-}


-------------------------------------------------------------------------------
--- Lisp Environment
-------------------------------------------------------------------------------
type Identifier = Text
type Evaluation = ResultIO (Env, Value)


newtype Env = Env
  { -- there definitely will be more fields
    bindings :: [(Identifier, Value)]
  }
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


-- | Look up the identifier in the environment
lookup :: Env -> Identifier -> Maybe Value
lookup (Env {bindings = bs}) sym = L.lookup sym bs


-- | Define a new binding for the given value and return a new Environment
define :: Env -> Identifier -> Value -> Env
define e@(Env {bindings = bs}) identifier value = e {bindings = (identifier, value) : bs}


instance Semigroup Env where
  (Env {bindings = bs}) <> (Env {bindings = bs'}) = Env {bindings = bs <> bs'}


instance Monoid Env where
  mempty = Env {bindings = []}


-------------------------------------------------------------------------------
--- Helpers
-------------------------------------------------------------------------------

-- TODO: Remove this function in favor of `Patterns`
-- This Function is in charge of expanding the environment
-- with the given bindings. Based on the pattern of each
-- binding it will decide whether to evaluate the argument
-- or not.
expand :: Env -> [(Expr, Expr)] -> ResultIO Env
expand env [] = ok env
expand env ((param, v) : rest) =
  case param of
    EAtom _ (Atom name) -> do
      -- Evaluate the arguments
      (env', arg) <- eval env v
      expand (define env' name arg) rest
    _otherwise -> todo (metadata param) $ "Make pattern matching possible for " <> show param


-------------------------------------------------------------------------------
--- Expressions and Values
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


instance Monoid Str where
  mempty = Str ""


instance ToText Str where
  toText (Str t) = t


-- Why not only Show? I want Show to be for internal use like displaying
-- error messages and such and Print to be Serene specific and the Lisp
-- print
class (Show a) => Printable a where
  print :: a -> Str


-------------------------------------------------------------------------------
--- Patterns
-------------------------------------------------------------------------------
data Pattern
  = PName Identifier
  | PList [Pattern]
  deriving stock (Eq, Show, Ord, Generic)
  deriving anyclass (NFData)


-------------------------------------------------------------------------------
--- Atoms
-------------------------------------------------------------------------------

newtype Atom = Atom Identifier
  deriving stock (Eq, Show, Generic, Ord)
  deriving anyclass (NFData)


instance Printable Atom where
  print (Atom t) = Str t


-------------------------------------------------------------------------------
--- Functions
-------------------------------------------------------------------------------

data Fn = Fn Env [Expr] Expr
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


instance Printable Fn where
  print (Fn _ params body) = "((λ " <> show params <> ") " <> show body <> ")"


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


instance Printable Type where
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
  | -- Internal nodes
    EDef Metadata Expr Expr
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


instance HasMetadata Expr where
  metadata (EAtom m _) = m
  metadata (EQuote m _) = m
  metadata (EQuasiQuote m _) = m
  metadata (EList m _) = m
  metadata (EString m _) = m
  metadata (EVector m _) = m
  metadata (EDef m _ _) = m


instance HasType Expr where
  typeOf (EAtom _ _) = TAtom
  typeOf (EQuote _ _) = TQuote
  typeOf (EQuasiQuote _ _) = TQuote
  typeOf (EList _ _) = TList
  typeOf (EString _ _) = TString
  typeOf (EVector _ _) = TVector
  typeOf (EDef _ _ e) = typeOf e


instance Printable Expr where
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
  print (EDef _ name expr) = "(def " <> print name <> " " <> print expr <> ")"


data BuiltinFn = BuiltinFn Identifier (Metadata -> Env -> [Expr] -> Evaluation)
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


instance Printable Value where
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
(.>) :: Evaluation -> Expr -> Evaluation
(.>) ev expr = do
  (env, _) <- ev
  eval env expr


infixl 9 .>


-------------------------------------------------------------------------------
--- Main evaluation logic
-------------------------------------------------------------------------------

eval :: Env -> Expr -> Evaluation
eval env (EAtom m (Atom sym)) = do
  case lookup env sym of
    Nothing -> failure m Can'tResolveSymbol sym
    Just v -> ok (env, v)

-- Definitions
eval env (EDef m (EAtom m' at@(Atom name)) expr) = do
  (env', value) <- eval env expr
  _ <- putTextLn $ ">> " <> show env'
  ok (define env' name value, VAtom m' at)
eval _ (EDef m _ _) = failure m MalformedSpecialForm "'def' has the following form: '(def SYMBOL EXPR)'"
-- /Definitions

eval env (EQuote m expr) = ok (env, VQuote m expr)
eval env (EString m str) = ok (env, VString m $ Str str)
eval env (EList m elements) =
  case first elements of
    Nothing -> ok (env, VNil m)
    Just first_ -> do
      let rest_ = rest elements
      (env', func) <- eval env first_
      case func of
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
              defSiteEnv <- expand env'' bindings
              -- execute the body
              eval defSiteEnv body
            GT ->
              -- Must curry the function and return a new function
              -- with the remaining parameters
              todo m "Curry the function"
        VBuiltinFn m' (BuiltinFn _ f) -> f m' env' rest_
        _anyOtherValue -> failure m Can'tCall $ toText $ print func
  where
    rest :: [a] -> [a]
    rest [] = []
    rest (_ : xs) = xs

    first :: [a] -> Maybe a
    first [] = Nothing
    first (x : _) = Just x
eval _ x = todo (metadata x) "Fix the evaluation"


evalValue :: Env -> Value -> ResultIO (Env, Value)
evalValue env (VQuote _ expr) = eval env expr
evalValue env v = ok (env, v)


{- | Evaluates all the expressions using the given environment
and flatten the result.
-}
mapEval :: Env -> [Expr] -> ResultIO (Env, [Value])
mapEval env = foldlM evalMany (env, [])
  where
    evalMany :: (Env, [Value]) -> Expr -> ResultIO (Env, [Value])
    evalMany (env', values) expr = do
      (env'', v) <- eval env' expr
      ok (env'', values ++ [v])


mapEvalV :: Env -> [Value] -> ResultIO (Env, [Value])
mapEvalV env = foldlM evalMany (env, [])
  where
    evalMany :: (Env, [Value]) -> Value -> ResultIO (Env, [Value])
    evalMany (env', values) x = do
      (env'', v) <- evalValue env' x
      ok (env'', values ++ [v])
