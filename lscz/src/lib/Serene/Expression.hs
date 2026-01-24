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
import Data.List.Split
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
  deriving stock (Eq, Generic, Show)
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
    VAtom _ _ (Atom name) -> do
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
  deriving stock (Eq, Generic, Ord, Show)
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
  deriving stock (Eq, Generic, Show)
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
  deriving stock (Eq, Generic, Ord, Show)
  deriving anyclass (NFData)


instance Printable Atom where
  print (Atom t) = Str t


-------------------------------------------------------------------------------
--- Number
-------------------------------------------------------------------------------

data Number = NI Integer | NF Double
  deriving stock (Eq, Generic, Ord, Show)
  deriving anyclass (NFData)


-------------------------------------------------------------------------------
--- Functions
-------------------------------------------------------------------------------

-- Fn Env Params Body
-- Params has to be a VSeq
data Fn = Fn Env Expr Expr
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


instance Printable Fn where
  print (Fn _ params body) = "(λ " <> print params <> " " <> print body <> ")"


-------------------------------------------------------------------------------
--- Macros
-------------------------------------------------------------------------------

-- Macro Env Params Body   (Params must be an ESeq)
data Macro = Macro Env Expr Expr
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


instance Printable Macro where
  print (Macro _ params body) = "(μ " <> print params <> " " <> print body <> ")"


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
  | TPi [Type] Type
  | TUnit
  | TQuote
  | TQuasiQuote
  | TSeq
  | TUnknown
  | TPlaceholder
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


class HasType a where
  typeOf :: a -> Type


instance HasType Type where
  typeOf TAtom = TUniverse 0
  typeOf TInteger = TUniverse 0
  typeOf TDouble = TUniverse 0
  typeOf TList = TUniverse 0
  typeOf (TUniverse n) = TUniverse $ n + 1
  typeOf TString = TUniverse 0
  typeOf (TFn _ _) = TUniverse 0
  typeOf TUnit = TUniverse 0
  typeOf TQuote = TUniverse 0
  typeOf TQuasiQuote = TUniverse 0
  typeOf TSeq = TUniverse 0
  typeOf (TPi _ _) = TUniverse 0 -- TODO: it has to be in the level of max(args levels, return level)
  typeOf TPlaceholder = TUniverse 0
  typeOf TUnknown = TUniverse 0


instance Printable Type where
  print TAtom = "Atom"
  print TInteger = "Integer"
  print TDouble = "Double"
  print TList = "List"
  print TSeq = "Seq"
  print (TUniverse n) = "Universe" <> show n
  print (TFn param ret) = "(-> " <> print param <> " " <> print ret <> ")"
  print (TPi args ret) = "(Π " <> print args <> " " <> print ret <> ")"
  print TString = "String"
  print TUnit = "Unit"
  print TQuote = "Quote"
  print TQuasiQuote = "QuasiQuote"
  print TPlaceholder = "It's type placeholder. If you're seeing this report it as a bug"
  print TUnknown = "Unknown"


instance Printable [Type] where
  print [] = ""
  print (t : ts) = print t <> " " <> print ts


-- getTypeCtorAtom :: Metadata -> Type -> Expr
-- getTypeCtorAtom m = EAtom m $ Atom $ typeName
--   where
--     typeName :: Type -> Identifier
--     typeName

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
  | EAnn Metadata Atom Expr
  | EQuote Metadata Expr
  | EQuasiQuote Metadata Expr
  | EUnquote Metadata Expr
  | EUnquoteSplice Metadata Expr
  | EList Metadata [Expr]
  | ESeq Metadata [Expr]
  | EString Metadata Text
  | ENumber Metadata Number
  | -- Internal nodes
    EDef Metadata Expr Expr
  | ELambda Metadata Expr Expr
  | EMu Metadata Expr Expr
  | ELet Metadata Expr Expr
  | -- We use ESplice only when trying to evaluate UnquoteSplice
    ESplice Metadata [Expr]
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


instance HasMetadata Expr where
  metadata (EAtom m _) = m
  metadata (EQuote m _) = m
  metadata (EQuasiQuote m _) = m
  metadata (EUnquote m _) = m
  metadata (EUnquoteSplice m _) = m
  metadata (EList m _) = m
  metadata (EString m _) = m
  metadata (ESeq m _) = m
  metadata (EDef m _ _) = m
  metadata (ELambda m _ _) = m
  metadata (ENumber m _) = m
  metadata (EMu m _ _) = m
  metadata (ESplice m _) = m
  metadata (ELet m _ _) = m
  metadata (EAnn m _ _) = m


instance HasType Expr where
  typeOf (EAtom _ _) = TAtom
  typeOf (EAnn _ _ t) = typeOf t
  typeOf (EQuote _ _) = TQuote
  typeOf (EQuasiQuote _ _) = TQuote
  typeOf (EList _ _) = TList
  typeOf (EString _ _) = TString
  typeOf (ESeq _ _) = TSeq
  typeOf (EDef _ _ e) = typeOf e
  typeOf (ENumber _ (NI _)) = TInteger
  typeOf (ENumber _ (NF _)) = TDouble
  typeOf (ELambda _ params body) = TFn [typeOf params] (typeOf body)
  typeOf _ = TPlaceholder


instance Printable [Expr] where
  print es = Str $ unwords (map (toText . print) es)


instance Printable Expr where
  print (EAtom _ sym) = print sym
  print (EList _ exprs) = Str $ "(" <> unwords (map (toText . print) exprs) <> ")"
  print (ESeq _ exprs) = Str $ "[" <> unwords (map (toText . print) exprs) <> "]"
  print (EQuote _ e) = "'" <> print e
  print (EQuasiQuote _ e) = "`" <> print e
  print (EUnquote _ e) = "," <> print e
  print (EUnquoteSplice _ e) = ",@" <> print e
  print (EString _ content) = "\"" <> Str content <> "\""
  print (EDef _ name expr) = "(def " <> print name <> " " <> print expr <> ")"
  print (ENumber _ (NI n)) = show n
  print (ENumber _ (NF f)) = show f
  print (ELambda _ params body) = "(λ " <> print params <> print body <> ")"
  print (EMu _ params body) = "(μ " <> print params <> print body <> ")"
  print (ESplice _ es) = Str $ unwords $ map (toText . print) es
  print (ELet _ bindings body) = "(let " <> print bindings <> print body <> ")"
  print (EAnn _ b v) = "(: " <> print b <> print v <> ")"


data BuiltinFn = BuiltinFn Identifier (Metadata -> Env -> [Expr] -> Evaluation)
  deriving stock (Generic)
  deriving anyclass (NFData)


instance S.Show BuiltinFn where
  show :: BuiltinFn -> String
  show (BuiltinFn name _) = toString name


instance Eq BuiltinFn where
  (BuiltinFn name _) == (BuiltinFn name' _) = name == name'


data Value
  = VAtom Metadata Type Atom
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
  | VMacro Metadata Macro
  -- \| VSyntax Metadata Expr
  deriving stock (Eq, Generic, Show)
  deriving anyclass (NFData)


instance HasMetadata Value where
  metadata (VAtom m _ _) = m
  metadata (VFn m _) = m
  metadata (VQuote m _) = m
  metadata (VType m _) = m
  metadata (VBuiltinFn m _) = m
  metadata (VNil m) = m
  metadata (VString m _) = m
  metadata (VSeq m _) = m
  metadata (VList m _) = m
  metadata (VMacro m _) = m
  metadata (VNumber m _) = m
  metadata (VCtor m) = m


instance Printable [Value] where
  print vs = Str $ unwords (map (toText . print) vs)


instance Printable Value where
  print (VAtom _ TUnknown sym) = print sym
  print (VAtom _ t sym) = "(: " <> print sym <> " " <> print t <> ")"
  print (VFn _ fn) = print fn
  print (VQuote _ e) = "'" <> print e
  print (VType _ t) = "'" <> print t
  print (VBuiltinFn _ (BuiltinFn name _)) = Str name
  print (VNil _) = "nil"
  print (VString _ content) = content
  print (VList _ vs) = Str $ "(" <> unwords (map (toText . print) vs) <> ")"
  print (VSeq _ vs) = Str $ "[" <> unwords (map (toText . print) vs) <> "]"
  print (VNumber _ (NI i)) = Str $ show i
  print (VNumber _ (NF d)) = Str $ show d
  print (VCtor _) = Str "not yet"
  print (VMacro _ macro) = print macro


instance HasType Value where
  typeOf (VAtom _ t _) = t
  typeOf (VQuote _ _) = TQuote
  typeOf (VString _ _) = TString
  typeOf (VNil _) = TUnit
  typeOf (VBuiltinFn _ _) = TPlaceholder
  typeOf (VFn {}) = TPlaceholder
  typeOf (VType _ t) = typeOf t
  typeOf (VNumber _ (NI _)) = TInteger
  typeOf (VNumber _ (NF _)) = TDouble
  typeOf _ = TPlaceholder


-------------------------------------------------------------------------------
--- Expr & Value Helpers
-------------------------------------------------------------------------------
(.>) :: Evaluation -> Expr -> Evaluation
(.>) ev expr = do
  (env, _) <- ev
  eval env expr


infixl 9 .>


-------------------------------------------------------------------------------
--- Macro Expansion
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
      -- Ideally, in the final implementation we need to verify the return
      -- type before evaluating the body.
      -- We want to return the call site env rather than defsite env
      ok (env, retVal)
  where
    expandEnv :: Env -> (Expr, Value) -> ResultIO Env
    expandEnv e (p, a) = case p of
      EAtom _ (Atom name) -> ok (define e name a)
      _otherwise -> todo (metadata p) $ "Make pattern matching possible for " <> show p
evaluateFn _ m _ _ = failure m MalformedSpecialForm "Function parameters should be a Seq"


expandMacro :: Env -> Metadata -> Macro -> [Expr] -> Evaluation
expandMacro env m (Macro defSite (ESeq _ params) body) args =
  case compare (length params) (length args) of
    LT -> failure m ArityMismatch $ "Expected " <> show (length params) <> " got " <> show (length args)
    GT -> do
      -- too few args: capture the provided ones and return a new (curried) macro
      let (toBind, restParams) = splitAt (length args) params
      defSite' <- foldM expandEnv defSite (zip toBind args)
      case viaNonEmpty head restParams of
        Nothing -> $(absurd) m
        Just x -> ok (env, VMacro m (Macro defSite' (ESeq (metadata x) restParams) body))
    EQ -> do
      let bindings = zip params args
      -- Populate the env for body
      defSite' <- foldM expandEnv defSite bindings
      -- execute the body
      (_, retVal) <- eval defSite' body
      -- We want to return the call site env rather than defsite env
      expr <- transform $ valueToExpr retVal
      (env', retVal') <- eval env expr
      ok (env', retVal')
  where
    expandEnv :: Env -> (Expr, Expr) -> ResultIO Env
    expandEnv e (p, a) = case p of
      EAtom meta (Atom name) -> ok (define e name (VQuote meta a))
      _otherwise -> todo (metadata p) $ "Make pattern matching possible for " <> show p
expandMacro _ m _ _ = failure m MalformedSpecialForm "Macro parameters should be a Seq"


-------------------------------------------------------------------------------
--- QuasiQuote/Unquote
-------------------------------------------------------------------------------

spliceExprs :: [Expr] -> [Expr]
spliceExprs = foldr reducer []
  where
    reducer (ESplice _ es) acc = es ++ acc
    reducer e acc = e : acc


-- QuasiQuote evaluation Rules:
-- Every expression will be replaced by it self except for:
--   A) Unquote: The expression will be evaluated and the value of evaluation will replace the
--               unquote expression.
--               Note: We need to convert the value to an expression.
--   B) UnquoteSplice: Which is the same as unquote but obviously the result will be spliced.
-- Note: The environment of evaluated unquote and unquote-splice will NOT carry over.
-- So, In `(list ,(define a 4) ,@(list a)) `a` would be undefined.
evalQQ :: Env -> Metadata -> Expr -> ResultIO Expr
evalQQ env m (EList m' es) = do
  exprs <- mapM (evalQQ env m) es
  ok $ EList m' $ spliceExprs exprs
evalQQ env m (ESeq m' es) = do
  exprs <- mapM (evalQQ env m) es
  ok $ ESeq m' $ spliceExprs exprs
evalQQ env _ (EUnquote _ e) = do
  (_, value) <- eval env e
  expr <- transform $ valueToExpr value
  ok expr
evalQQ env m (EUnquoteSplice _ e) = do
  (_, value) <- eval env e
  expr <- transform $ valueToExpr value
  case expr of
    ESeq _ es -> ok $ ESplice m es
    EList _ es -> ok $ ESplice m es
    _otherwise -> ok $ ESplice m [expr]
evalQQ _ _ expr = ok expr


valueToExpr :: Value -> Result Expr
valueToExpr (VAtom m _ atom) = ok $ EAtom m atom
-- valueToExpr (VAtom m t atom) = ok $ EAnn m atom $ getTypeCtorAtom t
valueToExpr (VNumber m num) = ok $ ENumber m num
valueToExpr (VBuiltinFn m _) = todo m "When we support types we have to deal with this"
valueToExpr (VQuote m (ESplice _ _)) = $(absurd) m
valueToExpr (VQuote _ e) = ok e
valueToExpr (VType m _) = todo m "When we support types we have to deal with this"
valueToExpr (VString m (Str s)) = ok $ EString m s
valueToExpr (VCtor m) = todo m "When we support types we have to deal with this"
valueToExpr (VNil m) = ok $ EList m []
valueToExpr (VSeq m vs) = do
  exprs <- mapM valueToExpr vs
  ok $ ESeq m exprs
valueToExpr (VList m vs) = do
  exprs <- mapM valueToExpr vs
  ok $ EList m exprs
-- NOTE: We're using the Function and Macro def site env here.
valueToExpr (VFn m (Fn _ params body)) = ok $ ELambda m params body
valueToExpr (VMacro m (Macro _ params body)) = ok $ EMu m params body


-------------------------------------------------------------------------------
--- Main evaluation logic
-------------------------------------------------------------------------------

eval :: Env -> Expr -> Evaluation
eval env (EAtom m (Atom sym)) = do
  case lookup env sym of
    Nothing -> failure m Can'tResolveSymbol sym
    Just v -> ok (env, v)
eval env (ENumber m n) = ok (env, VNumber m n)
eval env (EQuasiQuote m e) = do
  expr <- evalQQ env m e
  case expr of
    ESplice _ _ -> failure m Absurd "'splice' form outside of a list or seq is aburd"
    _otherwise -> ok (env, VQuote m expr)
-- Definitions
eval env (EDef _ (EAtom m' at@(Atom name)) expr) = do
  (env', value) <- eval env expr
  ok (define env' name value, VAtom m' (typeOf value) at)
eval _ (EDef m _ _) = failure m MalformedSpecialForm "'def' has the following form: '(def SYMBOL EXPR)'"
-- /Definitions
-- Lambad
eval env (ELambda m p@(ESeq _ _) body) = do
  ok (env, VFn m $ Fn env p body)
eval _ (ELambda m _ _) = failure m MalformedSpecialForm "Parameters of a function has to be a Seq"
-- /Lambda
-- Macro
eval env (EMu m p@(ESeq _ _) body) = do
  ok (env, VMacro m $ Macro env p body)
eval _ (EMu m _ _) = failure m MalformedSpecialForm "Parameters of a macro has to be a Seq"
-- /Macro
eval _ (EQuote m (ESplice _ _)) = $(absurd) m
eval env (EQuote m expr) = ok (env, VQuote m expr)
eval env (EString m str) = ok (env, VString m $ Str str)
eval env (ESeq m exprs) = do
  (env', vs) <- mapEval env exprs
  ok (env', VSeq m vs)
eval _ (EUnquote m _) = failure m Absurd "'unquote' form outside of a quasiquote is aburd"
eval _ (EUnquoteSplice m _) = failure m Absurd "'unquote-splice' form outside of a quasiquote is aburd"
eval _ (ESplice m _) = failure m Absurd "'splice' form outside of a quasiquote is aburd"
-- Let
eval env (ELet m (ESeq _ bs) body) = do
  bindings <- transform $ pairup (chunksOf 2 bs)
  finalEnv <- defBindings env bindings
  eval finalEnv body
  where
    pairup :: [[Expr]] -> Result [(Expr, Expr)]
    pairup [] = ok []
    pairup ([sym, expr] : es) = do
      rest <- pairup es
      ok $ (sym, expr) : rest
    pairup _ = $absurd m

    expandEnv :: Env -> (Expr, Expr) -> ResultIO Env
    expandEnv env_ (sym, expr) = case sym of
      EAtom _ (Atom name) -> do
        (env', v) <- eval env_ expr
        ok (define env' name v)
      _otherwise -> todo (metadata sym) $ "'let': Make pattern matching possible for " <> show sym

    defBindings :: Env -> [(Expr, Expr)] -> ResultIO Env
    defBindings = foldlM expandEnv
eval _ (ELet m _ _) = failure m MalformedSpecialForm "'let' has the form '(let [BINDINGS] BODY)"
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
        VMacro m' macro ->
          expandMacro env' m' macro rest_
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
