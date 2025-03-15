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
open import Data.Bool

{-# FOREIGN GHC import qualified Data.Text as T #-}
-- {-# BUILTIN NATURAL ℕ #-}

postulate
  putStrLn : String → IO ⊤

-- Forward decl
data Expr : Set
t? : Expr -> Bool

-- Fundamentals
data Atom : Set where
  intern : String -> Atom


data List (A : Set) : Set where
  [] : List A
  cons : A -> List A -> List A


data Expr where
  atom : Atom -> Expr
  list : List Expr -> Expr



t : Expr
t = atom (intern "t")

nil : Expr
nil = list []


atom? : Expr -> Expr
atom? (atom x) = t
atom? (list x) = nil

first : Expr -> Expr
first (atom x) = nil
first (list []) = nil
first (list (cons x y)) = x

rest : Expr -> Expr
rest (atom x) = nil
rest (list []) = nil
rest (list (cons x xs)) = list xs

eq? : Expr -> Expr -> Expr
eq? (atom (intern x)) (atom (intern y)) =  if x == y then t else nil
eq? (list []) (list []) = t
eq? x y = nil


-- evalζ : Expr -> Expr
-- evalζ (atom x) = atom x
-- evalζ (list []) = nil
-- evalζ (list (cons (atom (intern "atom?")) y)) = {!!}
-- evalζ (list (cons (list x) x₁)) = {!!}


cond : Expr -> Expr
cond (atom x) = {!!}
cond (list []) = nil
cond (list (cons (atom x) x₁)) = {!!}
cond (list (cons (list []) x₁)) = {!!}
cond (list (cons (list (cons x x₂)) x₁)) = {!!}

-- Helper functions

t? (atom (intern "t")) = true
t? _ = false
