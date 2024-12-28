module Serene where

open import Agda.Builtin.IO using (IO)
open import Agda.Builtin.Unit using (⊤)
open import Agda.Builtin.String using (String)
import Relation.Binary.PropositionalEquality as Eq
open import Data.Nat
open import Data.Bool

postulate putStrLn : String → IO ⊤
{-# FOREIGN GHC import qualified Data.Text as T #-}
{-# COMPILE GHC putStrLn = putStrLn . T.unpack #-}


data Symbol : Set where
  symbol : String -> String -> Symbol

const : {A B : Set} -> A -> B -> A
const a b = a

data List (T : Set) : Set where
  nil : List T
  cons : T -> List T -> List T

append : {T : Set} -> List T -> List T -> List T
append nil ys =  ys
append (cons x xs) ys =  cons x (append xs ys)


data Fin : ℕ -> Set where
  zero : ∀ {n} -> Fin (suc n)
  suc : ∀ {n} -> Fin n -> Fin (suc n)


_^^_ : ℕ -> ℕ -> ℕ
n ^^ zero = suc zero
n ^^ suc m = n * (n ^^ m)

-- get : ∀ {A}{n : ℕ} -> List A -> Fin n -> A
-- get (cons x xs) zero =  x
-- get (cons x xs) (suc n) = get xs n



main : IO ⊤
main = putStrLn "Hello world!"
