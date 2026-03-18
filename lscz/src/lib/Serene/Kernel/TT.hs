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

data Env
  = Env
  { binders :: [Value],
    typesCtx :: [(Name, Value)]
  }
  deriving stock (Show)


emptyEnv :: Env
emptyEnv =
  Env
    { binders = [],
      typesCtx = []
    }


lookupBinder :: Env -> Ix -> Maybe Value
lookupBinder (Env {binders}) (Ix ix) = binders !!? ix


lookupType :: Env -> Ix -> Maybe Value
lookupType (Env {typesCtx}) (Ix ix) = snd <$> typesCtx !!? ix


extendBinders :: Env -> Value -> Env
extendBinders env val = env {binders = val : binders env}


extendTypes :: Env -> Name -> Value -> Env
extendTypes env n ty = env {typesCtx = (n, ty) : typesCtx env}


contextDepth :: Env -> Lvl
contextDepth (Env {typesCtx}) = Lvl (length typesCtx)


-----------------------------------------------------------------------------
-- Terms and Values
-----------------------------------------------------------------------------

data Term
  = Var Ix
  | Lambda Name Term
  | App Term Term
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


data Closure = Closure Env Term


instance Show Closure where
  showsPrec p (Closure env body) =
    case runResult (eval (extendBinders env freshVar) body >>= quote depth) of
      Right t -> Text.Show.showsPrec p t
      Left _ -> Text.Show.showsPrec p body
    where
      depth = Lvl (length (binders env) + 1)
      freshVar = VNeutral (NVar (Lvl (length (binders env))))


data Value
  = VLam Name Closure
  | -- Pi contains a closure since we need a parameter later on to compute it
    -- Just like VLam.
    -- Also, the Value here correspond to the value that we get from evaluating the
    -- type of Pi's parameter. For example, in `Π(x : Vec 3 Foo). Fin x`, We evaluate
    -- `Vec 3 Foo` to a value
    VPi Name Value Closure
  | VU ULevel
  | VNeutral Neutral


instance Show Value where
  show = \case
    VU i -> "(U " <> show i <> ")"
    VNeutral n -> show n
    VLam n cls -> "(λ " <> show n <> ". " <> show cls <> ")"
    VPi n dom codom -> "(Π (" <> show n <> " : " <> show dom <> ") " <> show codom <> ")"


data Neutral
  = NVar Lvl
  | NApp Neutral Value


instance Show Neutral where
  show = \case
    NVar (Lvl l) -> "%" <> show l
    NApp n arg -> "(" <> show n <> " " <> show arg <> ")"


-----------------------------------------------------------------------------
-- Evaluation
-----------------------------------------------------------------------------
eval :: Env -> Term -> Result Value
eval env = \case
  Var ix -> case lookupBinder env ix of
    Just x -> ok x
    Nothing -> failure absurdMetadata OutOfRangeIndex (show ix)
  Lambda n t -> ok (VLam n $ Closure env t)
  Pi n a b -> do
    va <- eval env a
    ok (VPi n va $ Closure env b)
  U lvl -> ok $ VU lvl
  -- Since the type in Ann (second Term) has no computational value
  -- and the kernel terms should be well typed (second term should
  -- be in a normal form) We ignore it in evaluation.
  Ann t _ -> eval env t
  App f arg -> do
    vf <- eval env f
    varg <- eval env arg
    apply vf varg


apply :: Value -> Value -> Result Value
apply (VLam _ cls) arg = openClosure cls arg
apply (VNeutral ntrl) arg = ok $ VNeutral $ NApp ntrl arg
apply _ _ = failure absurdMetadata Can'tCall "Can't call anything beside functions"


openClosure :: Closure -> Value -> Result Value
openClosure (Closure env body) arg = eval (extendBinders env arg) body


-- ---------------------------------------------------------------------------
-- Quoting
-- ---------------------------------------------------------------------------
quote :: Lvl -> Value -> Result Term
quote depth = \case
  VU i -> ok (U i)
  VNeutral ntrl -> quoteNeutral depth ntrl
  VLam n cls -> do
    let freshVar = VNeutral (NVar depth)
    body <- openClosure cls freshVar
    quotedBody <- let Lvl depth' = depth in quote (Lvl $ depth' + 1) body
    ok (Lambda n quotedBody)
  VPi n dom cod -> do
    let freshVar = VNeutral (NVar depth)
    quotedDom <- quote depth dom
    codBody <- openClosure cod freshVar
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
defEq depth v1 v2 = (==) <$> quote depth v1 <*> quote depth v2


-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
normalize :: Env -> Term -> Result Term
normalize env tm = eval env tm >>= quote (contextDepth env)
