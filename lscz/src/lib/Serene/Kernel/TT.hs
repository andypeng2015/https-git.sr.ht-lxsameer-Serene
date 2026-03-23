{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2026,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.Kernel.TT where

import Serene.Core
import Text.Show qualified


type Name = Identifier
type ULevel = Int


-----------------------------------------------------------------------------
-- Indices and levels
-----------------------------------------------------------------------------

-- | De Bruijn index
newtype Ix = Ix Int
  deriving stock (Eq, Show)


-- | De Bruijn level
newtype Lvl = Lvl Int
  deriving stock (Eq, Show)


-----------------------------------------------------------------------------
-- Env
-----------------------------------------------------------------------------

newtype Env
  = Env
  { {- | A list of binders  and types to be used with de bruijn indexes.
    `Name` is for debugging and types only.
    -}
    binders :: [(Name, Value)]
  }
  deriving stock (Eq, Show)


emptyEnv :: Env
emptyEnv = Env {binders = []}


lookup :: Env -> Ix -> Maybe (Name, Value)
lookup (Env {binders}) (Ix ix) = binders !!? ix


extendBinders :: Env -> Name -> Value -> Env
extendBinders env name val = env {binders = (name, val) : binders env}


contextDepth :: Env -> Lvl
contextDepth (Env {binders}) = Lvl (length binders)


-----------------------------------------------------------------------------
-- Terms and Values
-----------------------------------------------------------------------------

data Term
  = Var Ix
  | Lambda Name Term
  | App Term Term
  | Let Name Term Term
  | Pi Name Term Term
  | U ULevel
  | Ann Term Term
  deriving stock (Eq)


instance Show Term where
  show = \case
    Var (Ix i) -> "%" <> show i
    U i -> "(U " <> show i <> ")"
    Ann t ty -> "(" <> show t <> " " <> show ty <> ")"
    App f arg -> "(" <> show f <> " " <> show arg <> ")"
    Lambda n body -> "(λ " <> show n <> ". " <> show body <> ")"
    Pi n dom codom -> "(Π (" <> show n <> " : " <> show dom <> ") " <> show codom <> ")"
    Let n binder body -> "(let [" <> show n <> " " <> show binder <> "] " <> show body <> ")"


-- Name is just for debugging purposes
data Closure = Closure Name Env Term
  deriving stock (Eq)


instance Show Closure where
  showsPrec p (Closure n env body) =
    case runResult (eval (extendBinders env n freshVar) body >>= quote depth) of
      Right t -> Text.Show.showsPrec p t
      Left _ -> Text.Show.showsPrec p body
    where
      depth = Lvl (length (binders env) + 1)
      freshVar = VNeutral (NVar (Lvl (length (binders env))))


data Value
  = VLam Name Closure
  | VNeutral Neutral
  | -- Pi contains a closure since we need a parameter later on to compute it
    -- Just like VLam.
    -- Also, the Value here correspond to the value that we get from evaluating the
    -- type of Pi's parameter. For example, in `Π(x : Vec 3 Foo). Fin x`, We evaluate
    -- `Vec 3 Foo` to a value
    VPi Name Value Closure
  | VU ULevel
  deriving stock (Eq)


instance Show Value where
  show = \case
    VU i -> "(U " <> show i <> ")"
    VPi n dom codom -> "(Π (" <> show n <> " : " <> show dom <> ") " <> show codom <> ")"
    VNeutral n -> show n
    VLam n cls -> "(λ " <> show n <> ". " <> show cls <> ")"


data Neutral
  = NVar Lvl
  | NApp Neutral Value
  deriving stock (Eq)


instance Show Neutral where
  show = \case
    NVar (Lvl l) -> "%" <> show l
    NApp n arg -> "(" <> show n <> " " <> show arg <> ")"


-----------------------------------------------------------------------------
-- Evaluation
-----------------------------------------------------------------------------
eval :: Env -> Term -> Result Value
eval env = \case
  Var ix -> case lookup env ix of
    Just (_, x) -> ok x
    Nothing -> failure absurdMetadata OutOfRangeIndex (show ix)
  Lambda n t -> ok (VLam n $ Closure n env t)
  Pi n a b -> do
    va <- eval env a
    ok (VPi n va $ Closure n env b)
  U lvl -> ok $ VU lvl
  Let n tm body -> do
    vtm <- eval env tm
    eval (extendBinders env n vtm) body
  -- Since the type in Ann (second Term) has no computational value
  -- and the kernel terms should be well typed (second term should
  -- be in a normal form) We ignore it in evaluation.
  Ann t _ -> eval env t
  App f arg -> do
    vf <- eval env f
    varg <- eval env arg
    apply vf varg


apply :: Value -> Value -> Result Value
apply (VLam _ cls) arg = applyClosure cls arg
apply (VNeutral ntrl) arg = ok $ VNeutral $ NApp ntrl arg
apply _ _ = failure absurdMetadata Can'tCall "Can't call anything beside functions"


applyClosure :: Closure -> Value -> Result Value
applyClosure (Closure n env body) arg = eval (extendBinders env n arg) body


-- ---------------------------------------------------------------------------
-- Quoting
-- ---------------------------------------------------------------------------
quote :: Lvl -> Value -> Result Term
quote depth = \case
  VU i -> ok (U i)
  VNeutral ntrl -> quoteNeutral depth ntrl
  VLam n cls -> do
    let freshVar = VNeutral (NVar depth)
    body <- applyClosure cls freshVar
    quotedBody <- let Lvl depth' = depth in quote (Lvl $ depth' + 1) body
    ok (Lambda n quotedBody)
  VPi n dom cod -> do
    let freshVar = VNeutral (NVar depth)
    quotedDom <- quote depth dom
    codBody <- applyClosure cod freshVar
    quotedCod <- let Lvl depth' = depth in quote (Lvl $ depth' + 1) codBody
    ok (Pi n quotedDom quotedCod)


lvlToIx :: Lvl -> Lvl -> Ix
lvlToIx (Lvl depth) (Lvl l) = Ix (depth - l - 1)


quoteNeutral :: Lvl -> Neutral -> Result Term
quoteNeutral depth = \case
  NVar lvl -> ok (Var (lvlToIx depth lvl))
  NApp ntrl arg -> App <$> quoteNeutral depth ntrl <*> quote depth arg


-- ---------------------------------------------------------------------------
-- Definition equality check
-- ---------------------------------------------------------------------------
defEq :: Lvl -> Value -> Value -> Result Bool
defEq depth v1 v2 = case (v1, v2) of
  (VU i, VU j) ->
    ok (i == j)
  (VNeutral n1, VNeutral n2) ->
    defEqNeutral depth n1 n2
  (VPi _ dom1 cod1, VPi _ dom2 cod2) -> do
    domEq <- defEq depth dom1 dom2
    if not domEq
      then ok False
      else do
        let x = VNeutral (NVar depth)
            Lvl d = depth
            depth' = Lvl (d + 1)
        body1 <- applyClosure cod1 x
        body2 <- applyClosure cod2 x
        defEq depth' body1 body2

  -- Compare functions extensionally / with eta:
  -- f ≡ g  iff  f x ≡ g x  for a fresh neutral x
  (VLam _ _, _) -> defEqFun depth v1 v2
  (_, VLam _ _) -> defEqFun depth v1 v2
  _otherwise -> ok False


defEqFun :: Lvl -> Value -> Value -> Result Bool
defEqFun depth f g = do
  let x = VNeutral (NVar depth)
      Lvl d = depth
      depth' = Lvl (d + 1)
  fx <- apply f x
  gx <- apply g x
  defEq depth' fx gx


defEqNeutral :: Lvl -> Neutral -> Neutral -> Result Bool
defEqNeutral depth n1 n2 = case (n1, n2) of
  (NVar l1, NVar l2) ->
    ok (l1 == l2)
  (NApp f1 a1, NApp f2 a2) -> do
    fEq <- defEqNeutral depth f1 f2
    if not fEq
      then ok False
      else defEq depth a1 a2
  _otherwise -> ok False


-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
normalize :: Env -> Term -> Result Term
normalize env tm = eval env tm >>= quote (contextDepth env)
