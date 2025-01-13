module Serene where

open import Agda.Builtin.IO using (IO)
open import Agda.Builtin.Unit using (⊤)
open import Agda.Builtin.String using (String)
open import Data.String.Properties using (_==_)
open import Data.Bool
open import Data.Product
open import Data.Maybe

import Relation.Binary.PropositionalEquality as Eq
open import Data.Nat
open import Data.Bool

postulate putStrLn : String → IO ⊤
{-# FOREIGN GHC import qualified Data.Text as T #-}
{-# COMPILE GHC putStrLn = putStrLn . T.unpack #-}
-- {-# BUILTIN NATURAL ℕ #-}



data Symbol : Set where
  -- NS -> Name -> Symbol
  symbol : String -> String -> Symbol

data Location : Set where
  _＠_×_ : String -> ℕ -> ℕ -> Location



record Metadata : Set where
  field
    location : Location

data Number : Set where
  ℕ′ : ℕ -> Number


data Environment ( T : Set ) : Set where
  ∅ : Environment T
  def : String -> T -> Environment T -> Environment T

data Type : Set where
  nat : ℕ -> Type
  fnType : (argType retType : Type) -> Type

data Expression (T : Set) : Set where
  sym : T -> Symbol -> Expression T
  number : T -> ℕ -> Expression T
  fn : T -> Expression T -> Expression T -> Expression T
  type : T -> Type -> Expression T
  app : T -> Expression T -> Expression T -> Expression T

Expr : Set
Expr = Expression Metadata

Env : Set
Env = Environment Expr

lookup : Env -> String -> Maybe Expr
lookup ∅ _ = nothing
lookup (def name' x env) name = if name == name' then just x else lookup env name


data IsSymbol : Expr -> Set where
  sym- : ( a : Metadata ) -> ( s : Symbol ) -> IsSymbol (sym a s)

lookupSymbol : {e : Expr } -> Env -> IsSymbol e -> Maybe Expr
lookupSymbol ∅ _ = nothing
lookupSymbol env (sym- _ (symbol ns s)) = lookup env s

l1 : Location
l1 = "foo" ＠ 2 × 2

m1 : Metadata
m1 = record { location = l1 }
ex1 : Env
ex1 = def "sym1" (number m1 4) ∅

sym1 : Expr
sym1 = sym m1 (symbol "ns1" "sym1")

sym2 : ( m : Metadata ) ( n s : String ) -> IsSymbol (sym m (symbol n s))
sym2 m n s =  sym- m (symbol n s)


eval : Env -> Expr -> Expr
eval env (sym m s) = lookupSymbol env (sym- s)
eval _ expr = expr


  -- type : T ->

data List (T : Set) : ℕ -> Set where
  nil : List T 0
  cons : {n : ℕ} -> T -> List T n -> List T (suc n)

append : {T : Set} {n m : ℕ } -> List T m -> List T n -> List T (m + n)
append nil ys =  ys
append (cons x xs) ys = cons x (append xs ys)

data Fin : ℕ -> Set where
  zero : ∀ {n} -> Fin (suc n)
  suc : ∀ {n} -> Fin n -> Fin (suc n)


-- record Show {a} (A : Set a) : Set a where
--   field
--     show : A -> String

-- open Show {{...}} public

-- instance
--   SymbolShow : ∀ {a} {A : Set a} {n : ℕ } -> Show (List A n)
--   show {{ListShow}} =

-- get : ∀ {A}{n : ℕ} -> List A -> Fin n -> A
-- get (cons x xs) zero =  x
-- get (cons x xs) (suc n) = get xs n



main : IO ⊤
main = putStrLn "Hello world!"
