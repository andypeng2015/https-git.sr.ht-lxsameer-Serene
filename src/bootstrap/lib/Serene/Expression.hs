{-# LANGUAGE DataKinds #-}
{-# LANGUAGE DeriveAnyClass #-}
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
module Serene.Expression where

import Control.Monad
import Data.List qualified as L
import Serene.Metadata
import Serene.Result
import Text.Show qualified as S
import Prelude hiding (Type, absurd, first, intercalate, print, universe)


-- The original idea was to support patterns on the bootstrap version as well
-- but with the change of bootstrapping strategy the goal is not to have a
-- fullFledged Serene implementation. We just need to start hosting the compiler
-- in Serene itself as soon as possible. And complete it incrementally.
-- With that in mind, we will stick to a dynamic simple Serene'ish lisp for
-- stage zero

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


data Env = Env
  { -- there definitely will be more fields
    bindings :: [(Identifier, Value)],
    depth :: Natural -- Zero means root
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
  (Env {bindings = bs, depth = d}) <> (Env {bindings = bs', depth = d'}) =
    Env
      { bindings = bs <> bs',
        -- Puts one extra layer in depth
        depth = max d d' + 1
      }


instance Monoid Env where
  mempty = Env {bindings = [], depth = 0}


expand :: Env -> [(Value, Value)] -> ResultIO Env
expand env [] = ok env
expand env ((param, v) : rest) =
  case param of
    VAtom _ (Atom name) -> do
      -- Evaluate the arguments
      expand (define env name v) rest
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
-- Due to the bootstrapping changes we don't use patterns anymore, we keep it
-- here for reference only
data Pattern
  = PName Metadata Identifier
  | PList Metadata [Pattern]
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


instance HasMetadata Pattern where
  metadata (PName m _) = m
  metadata (PList m _) = m


-- | Convert the given expression to a pattern
toPattern :: Expr -> Result Pattern
toPattern (EAtom m (Atom name)) = ok $ PName m name
toPattern (ESeq m xs) = do
  ps <- mapM toPattern xs
  ok $ PList m ps
toPattern expr = failure (metadata expr) MalformedPattern $ show expr


foldMatches :: [(Pattern, Value)] -> Maybe [(Identifier, Value)]
foldMatches = foldM step mempty
  where
    step :: [(Identifier, Value)] -> (Pattern, Value) -> Maybe [(Identifier, Value)]
    step acc (p, v) = do
      b <- match p v
      Just $ acc <> b


match :: Pattern -> Value -> Maybe [(Identifier, Value)]
match (PName _ name) v = Just [(name, v)]
match (PList _ ps) (VSeq _ vs) = foldMatches (zip ps vs)
match (PList _ ps) (VList _ vs) = foldMatches (zip ps vs)
match (PList _ _) _ = Nothing


-------------------------------------------------------------------------------
--- Atoms
-------------------------------------------------------------------------------

newtype Atom = Atom Identifier
  deriving stock (Eq, Show, Generic, Ord)
  deriving anyclass (NFData)


instance Printable Atom where
  print (Atom t) = Str t


-------------------------------------------------------------------------------
--- Number
-------------------------------------------------------------------------------

data Number = NI Integer | NF Double
  deriving stock (Eq, Show, Generic, Ord)
  deriving anyclass (NFData)


-------------------------------------------------------------------------------
--- Functions
-------------------------------------------------------------------------------

-- Fn Env Params Body
-- Params has to be a VSeq
data Fn = Fn Env Expr Expr
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


instance Printable Fn where
  print (Fn _ params body) = "(λ " <> print params <> print body <> ")"


-------------------------------------------------------------------------------
--- Type stuff
-------------------------------------------------------------------------------

data Type
  = TAtom
  | TInteger
  | TDouble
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
  | ESeq Metadata [Expr]
  | EString Metadata Text
  | ENumber Metadata Number
  | -- Internal nodes
    EDef Metadata Expr Expr
  | ELambda Metadata Expr Expr
  -- \| ESyntax Metadata Syntax
  deriving stock (Eq, Show, Generic)
  deriving anyclass (NFData)


instance HasMetadata Expr where
  metadata (EAtom m _) = m
  metadata (EQuote m _) = m
  metadata (EQuasiQuote m _) = m
  metadata (EList m _) = m
  metadata (EString m _) = m
  metadata (ESeq m _) = m
  metadata (EDef m _ _) = m
  metadata (ELambda m _ _) = m
  metadata (ENumber m _) = m


instance HasType Expr where
  typeOf (EAtom _ _) = TAtom
  typeOf (EQuote _ _) = TQuote
  typeOf (EQuasiQuote _ _) = TQuote
  typeOf (EList _ _) = TList
  typeOf (EString _ _) = TString
  typeOf (ESeq _ _) = TVector
  typeOf (EDef _ _ e) = typeOf e
  typeOf (ENumber _ (NI _)) = TInteger
  typeOf (ENumber _ (NF _)) = TDouble
  typeOf (ELambda _ params body) = TFn [typeOf params] (typeOf body)


instance Printable Expr where
  print (EAtom _ sym) = print sym
  print (EList _ exprs) = Str $ "(" <> unwords (map (toText . print) exprs) <> ")"
  print (ESeq _ exprs) = Str $ "[" <> unwords (map (toText . print) exprs) <> "]"
  print (EQuote _ e) = "'" <> print e
  print (EQuasiQuote _ e) = "`" <> print e
  print (EString _ content) = "\"" <> Str content <> "\""
  print (EDef _ name expr) = "(def " <> print name <> " " <> print expr <> ")"
  print (ENumber _ (NI n)) = Str $ show @Text n
  print (ENumber _ (NF f)) = Str $ show @Text f
  print (ELambda _ params body) = "(λ " <> print params <> print body <> ")"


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
  | VNumber Metadata Number
  | VFn Metadata Fn
  | VBuiltinFn Metadata BuiltinFn
  | VQuote Metadata Expr
  | VType Metadata Type
  | VString Metadata Str
  | VCtor Metadata
  | VNil Metadata
  | VSeq Metadata [Value]
  | VList Metadata [Value]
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
  print (VList _ vs) = Str $ "(" <> unwords (map (toText . print) vs) <> ")"
  print (VSeq _ vs) = Str $ "[" <> unwords (map (toText . print) vs) <> "]"


instance HasType Value where
  typeOf (VAtom _ _) = TAtom
  typeOf (VQuote _ _) = TQuote
  typeOf (VString _ _) = TString
  typeOf (VNil _) = TUnit
  typeOf (VBuiltinFn _ _) = TPlaceholder
  typeOf (VFn {}) = TPlaceholder
  typeOf (VType _ t) = typeOf t
  typeOf (VNumber _ (NI _)) = TInteger
  typeOf (VNumber _ (NF _)) = TDouble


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

-- Due to bootstrapping changes we won't do it this way
-- evaluateFn :: Env -> Metadata -> Fn -> [Value] -> Evaluation
-- evaluateFn _ m (Fn _ []) _ = $absurd m
-- evaluateFn env m (Fn defenv definitions) vs = evalBody definitions
--   where
--     evalBody [] = failure m NoMatchFound "Couldn't match the arguments and parameters"
--     -- Since the match function will not use the top ESeq form's metadata
--     -- and only use metadata from individual elements
--     evalBody ((params, body) : defs) = case match params $ VSeq absurdMetadata vs of
--       Nothing -> evalBody defs
--       Just bs -> do
--         let env' = defenv <> mempty {bindings = bs}
--         -- When calling the body, and returning from the function,
--         -- we use the call site's env rather than function's env.
--         (_, value) <- eval env' body
--         ok (env, value)
evaluateFn :: Env -> Metadata -> Fn -> [Value] -> Evaluation
evaluateFn env m (Fn defSite (ESeq _ params) body) args =
  case compare (length params) (length args) of
    LT -> failure m ArityMismatch $ "Expected " <> show (length params) <> " got " <> show (length args)
    GT -> do
      -- too few args: capture the provided ones and return a new (curried) function
      let (toBind, restParams) = splitAt (length args) params
      defSite' <- foldM expandEnv defSite (zip toBind args)
      case viaNonEmpty head restParams of
        Nothing -> $(absurd) m
        Just x -> ok (env, VFn m (Fn defSite' (ESeq (metadata x) restParams) body))
    EQ -> do
      let bindings = zip params args
      -- Populate the env for body
      defSite' <- foldM expandEnv defSite bindings
      -- execute the body
      (_, retVal) <- eval defSite' body
      -- We want to return the call site env rather than defsite env
      ok (env, retVal)
  where
    expandEnv :: Env -> (Expr, Value) -> ResultIO Env
    expandEnv e (p, a) = case p of
      EAtom _ (Atom name) -> ok (define e name a)
      _otherwise -> todo (metadata p) $ "Make pattern matching possible for " <> show p
evaluateFn _ m _ _ = failure m MalformedSpecialForm "Function parameters should be a Seq"


eval :: Env -> Expr -> Evaluation
eval env (EAtom m (Atom sym)) = do
  case lookup env sym of
    Nothing -> failure m Can'tResolveSymbol sym
    Just v -> ok (env, v)
eval env (ENumber m n) = ok (env, VNumber m n)
-- Definitions
eval env (EDef _ (EAtom m' at@(Atom name)) expr) = do
  (env', value) <- eval env expr
  ok (define env' name value, VAtom m' at)
eval _ (EDef m _ _) = failure m MalformedSpecialForm "'def' has the following form: '(def SYMBOL EXPR)'"
-- /Definitions
-- Lambad
eval env (ELambda m p@(ESeq _ _) body) = do
  ok (env, VFn m $ Fn env p body)
eval _ (ELambda m _ _) = failure m MalformedSpecialForm "Parameters of a function has to be a Seq"
-- /Lambda
eval env (EQuote m expr) = ok (env, VQuote m expr)
eval env (EString m str) = ok (env, VString m $ Str str)
eval env (ESeq m exprs) = do
  (env', vs) <- mapEval env exprs
  ok (env', VSeq m vs)

-- Application
eval env (EList m elements) =
  case first elements of
    Nothing -> ok (env, VNil m)
    Just first_ -> do
      let rest_ = rest elements
      -- Evaluate the first element, the result has to be function of some sort.
      (env', func) <- eval env first_
      case func of
        -- Regular functions defined via lambda
        VFn _ f -> do
          (env'', vals) <- mapEval env' rest_
          evaluateFn env'' m f vals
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
