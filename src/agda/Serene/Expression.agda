-- Serene programming language
-- Copyright (C) 2019-2025 Sameer Rahmani <lxsameer@lxsameer.com>
--
-- This program is free software: you can redistribute it and/or modify
-- it under the terms of the GNU General Public License as published by
-- the Free Software Foundation, either version 3 of the License, or
-- (at your option) any later version.
--
-- This program is distributed in the hope that it will be useful,
-- but WITHOUT ANY WARRANTY; without even the implied warranty of
-- MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
-- GNU General Public License for more details.
--
-- You should have received a copy of the GNU General Public License
-- along with this program.  If not, see <https://www.gnu.org/licenses/>.
module Serene.Expression where

open import Agda.Primitive
open import Agda.Builtin.Nat
open import Agda.Builtin.List
open import Agda.Builtin.String

open import Serene.Utils


data Type : Nat -> Set

data Environment {u} (a : Set u) : Set u where
  ∅ : Environment a
  def : Environment a -> String -> a -> Environment a


λ' : ∀ {u w z} {e : Set z} -> Environment e -> Set u -> Set w -> Set (u ⊔ w ⊔ z)
λ' env arg body = env -> arg -> body

-- data Lambda {u w z} : {e : Set z} -> Environment e -> Set u -> Set w -> Set (u ⊔ w ⊔ z)  where
--   lambda : ∀ {u w z} {a : Set u} {b : Set w} {c : Set z} -> (e : Environment c) -> a -> b -> Lambda e a b


Apply : ∀ {a b c} -> (e : Environment c) -> λ e a b -> a -> b
Apply env f a = {!!}

-- Π' : {n m : Nat} -> Type n -> Lambda (Type n) (Type m) -> Type (max m n)
-- Π' A B = Apply B A

data Type  where
  U : (n : Nat) -> Type n
  Unit : Type zero
  Bottom : Type zero
  -- Pi : {n m : Nat} {A : Type n} {B : Type n -> Type m} -> (Π' A B) -> Type (max m n) --




-- data Lambda {m n : Nat} : (A : Type n) -> (B : Type m) -> Set where
--   λ' : ∀ {m n : Nat} -> (A : Type n) -> (B : Type m) -> Lambda A B

-- data Term : {n : Nat} -> Type n -> Set where
--   Var : {n : Nat} -> String -> (t : Type n) -> Term t
--   ⊤ : Term Unit
--   ⊥ : Term Bottom
--   Lam : {n m : Nat} { a : Type n} {b : Type m} -> (Term a -> Term b) -> Term (Pi a (λ _ -> b))
--   App : {n : Nat} {a b : Type n} -> Term (Pi a (λ x -> b)) -> Term a -> Term b
--   Ann : {n : Nat} {t : Type n} -> Term t -> (u : Type n) -> Term u

-- data HList : {m : Nat} { t : Type m } -> (n : Nat) -> Term t -> Set where
--   Nil : HList zero ⊤
--   Cons : {n m m' : Nat} {t : Type m} {t' : Type m'} -> (A : Term t) -> HList n A -> (B : Term t') -> HList (suc n) B

-- mutual
--   data Normal : {n : Nat} -> Type n -> Set where
--     neutral : {n : Nat} {t : Type n} -> Neutral t -> Normal t
--     value : {n : Nat} {t : Type n} -> Value t -> Normal t

--   data Neutral : {n : Nat} -> Type n -> Set where
--     var : {n : Nat} -> String -> (t : Type n) -> Neutral t
--     app : {n : Nat} {a b : Type n} -> Neutral (Pi a (λ x -> b)) -> Normal a -> Neutral b

--   data Value : {n : Nat} -> Type n -> Set where
--     lam : {n : Nat} {a b : Type n} -> String -> Normal b -> Value (Pi a (λ x -> b))
--     ⊤v : Value Unit
--     ⊥v : Value Bottom


-- eval : {n m : Nat} {t : Type n} {t' : Type m} -> Env -> Term t -> Result (Pair Env (Value t'))
-- eval env x = {!!}
