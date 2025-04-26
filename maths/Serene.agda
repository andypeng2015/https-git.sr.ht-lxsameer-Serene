module Serene where

open import Agda.Builtin.IO using (IO)
open import Agda.Builtin.String using (String)
open import Agda.Builtin.Nat
open import Agda.Builtin.Bool
open import Data.String.Properties renaming (_==_ to _string==_)
import Relation.Binary.PropositionalEquality as Eq

-- {-# BUILTIN NATURAL ℕ #-}

variable
  n m : Nat


data Metadata : Set where

variable
  Ω : Metadata

data Type : Nat -> Set
data Expr : {l : Nat} ->  Type l -> Set

data List (A : Set) : Set where
  [] : List A
  cons : A -> List A -> List A


if_then_else_ : {A : Set} -> Bool -> A -> A -> A
if true then a else _ = a
if _ then _ else a = a

_&&_ : (a b : Bool) -> Bool
true && true = true
_ && _ = false

_||_ : (a b : Bool) -> Bool
false || false = false
_ || _ = true

_⊔_ : (x y : Nat) -> Nat
x ⊔ y = if ((x == y) || (x < y)) then y else x

data Boolean : Set where
  #t : Boolean
  #f : Boolean


data Type where
  universe : (n : Nat) -> Type n
  symbol : String -> Type zero
  bool : Boolean -> Type zero
  Σ : {n m : Nat} -> Type n -> Type m -> Type (m ⊔ n)
  Π : {n m : Nat} -> Type n -> Type m -> Type (m ⊔ n)

variable
  t : Type n
  t' : Type m

data Expr where
  atom : Metadata -> (s : String) -> Expr (symbol s)
  type : Metadata -> (t : Type n) -> Expr (universe n)

  λ' :  Metadata -> Expr t -> Expr t' -> Expr (Π t t')
  app : Metadata -> Expr (Π t t') -> Expr t -> Expr t'

  σ' : Metadata -> Expr t -> Expr t' -> Expr (Σ t t')


variable
  e : Expr t
  e' : Expr t'
  es : { n : Nat} {t : Type n} -> List (Expr t)

data Value : {l : Nat} → Type l → Set where
  VAtom : Metadata → (s : String) → Value (symbol s)
  VType : Metadata → (t : Type n) → Value (universe n)
  VLambda : Metadata → Expr t → Expr t' → Value (Π t t')
  VSigma : Metadata → Value t → Value t' → Value (Σ t t')


infer : {n : Nat} {t : Type n} -> Expr t -> Type n
infer {t = ty} _ = ty


data Maybe (A : Set) : Set where
  nothing : Maybe A
  just : A -> Maybe A

data Context : Set where
  ∅ : Context
  _,_::_ : {s : String} -> Context -> Value (symbol s) -> Value t -> Context

lookup : Context -> String -> Maybe (Value t)
lookup ∅ s = nothing
lookup (Γ , VAtom _ sym :: x) s = if (s string== sym) then (just x) else (lookup Γ s)
