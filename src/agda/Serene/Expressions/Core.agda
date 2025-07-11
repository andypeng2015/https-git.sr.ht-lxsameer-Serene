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
module Serene.Expressions.Core where


open import Agda.Primitive

open import Serene.Utils
open import Serene.Environment


record Expression {u w} (A : Set u) (V : Set w) : Set (u ⊔ w) where
  field
    eval : A -> Env V -> Result (Cons (Env V) V)

open Expression {{...}} public
