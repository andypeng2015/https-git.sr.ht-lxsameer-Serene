module Serene where

open import Agda.Builtin.IO using (IO)
open import Agda.Builtin.Unit using (⊤)
open import Agda.Builtin.String using (String)
open import Data.String.Properties using (_==_)
open import Data.Bool
open import Data.Product
open import Data.Maybe
open import Data.String.Base
open import Data.Tree.AVL.IndexedMap
import Relation.Binary.PropositionalEquality as Eq
open import Data.Nat
open import Data.Bool

{-# FOREIGN GHC import qualified Data.Text as T #-}
-- {-# BUILTIN NATURAL ℕ #-}

postulate
  putStrLn : String → IO ⊤

data Location : Set where
  _::_ : ℕ -> ℕ -> Location

record Metadata : Set where
  inductive
  constructor at
  field
    ns : String
    location : Location
    path : Maybe Metadata


data Universe : Set where
  universe : Universe

data Type' : Set where
  Fn' : Type' -> Type'
  Cons' : Type' -> Type'
  Unkown' : Type'

data Expr : Set
lookupType = Maybe String -> String -> Maybe Expr

record Env : Set

data Expr where
  symbol : Metadata -> Maybe String -> String -> Expr
  fn : Metadata ->  Expr -> Expr -> Expr
  err : Metadata -> String -> Expr
  type : Metadata -> Type' -> Expr
  app : Metadata -> Expr -> Expr -> Expr

data Closure : Set where
  _::_ : Env -> Expr -> Closure

get-metadata : Expr -> Metadata
get-metadata (symbol m _ _) = m
get-metadata (fn m _ _) = m
get-metadata (err m _) = m
get-metadata (type m _) = m
get-metadata (app m _ _) = m


record Env where
  inductive
  constructor Γ
  field
    name : String
    table : Map Env

just-or-err : Env -> Metadata -> Maybe Expr -> String -> Expr
just-or-err env m (just x) _ =  x
just-or-err env m nothing msg = err m msg

symbol-name : Maybe String -> String -> String
symbol-name (just x) name =  x ++ "/" ++ name
symbol-name nothing name = name


eval : Env -> Expr -> Closure
eval env@(Γ name lookup define) (symbol m ns sym)  = env :: expr'
  where
    msg = "Can not resolve symbol '" ++ symbol-name ns sym ++ "'"
    maybe-expr = lookup ns sym
    expr' = just-or-err env m maybe-expr msg

eval env expr =  env :: expr
