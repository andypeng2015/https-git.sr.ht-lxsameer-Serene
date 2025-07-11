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
module Serene.Utils where

open import Agda.Primitive
open import Agda.Builtin.Bool
open import Agda.Builtin.String
open import Agda.Builtin.Nat

open import Serene.Error

if_then_else_ : ∀ {n} {a : Set n} -> Bool -> a -> a -> a
if true then a else b = a
if false then a else b = b

string= : String -> String -> Bool
string= = primStringEquality

record Σ {a b} (A : Set a) (B : A → Set b) : Set (a ⊔ b) where
  constructor _,_
  field
    fst : A
    snd : B fst

-- Pair
Pair : ∀ {a b} → Set a → Set b → Set (a ⊔ b)
Pair A B = Σ A (λ _ → B)

cons : ∀ {a b} {A : Set a} {B : Set b} → A → B → Pair A B
cons x y = x , y


car : ∀ {a b} {A : Set a} {B : Set b} → Pair A B → A
car = Σ.fst

cdr : ∀ {a b} {A : Set a} {B : Set b} → Pair A B → B
cdr = Σ.snd

--- Nat
max : Nat -> Nat -> Nat
max zero n = n
max (suc m) n = max m n

---
data Result {u} (A : Set u) : Set u  where
  ok : A -> Result A
  err : Error -> Result A
