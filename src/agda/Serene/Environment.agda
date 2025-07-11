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
module Serene.Environment where

open import Agda.Builtin.String
open import Agda.Builtin.Maybe
open import Serene.Utils

data Env {u} (A : Set u) : Set u where
  empty : Env A
  define : Env A -> String -> A ->  Env A


lookup : ∀ {u} { A : Set u } -> Env A -> String -> Maybe A
lookup empty name = nothing
lookup (define env x x₁) name = if string= x name then just x₁ else lookup env name
