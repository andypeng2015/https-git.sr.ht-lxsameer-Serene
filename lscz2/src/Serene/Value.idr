{- Serene programming language
Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>

This program is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.

This program is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
GNU General Public License for more details.

You should have received a copy of the GNU General Public License
along with this program.  If not, see <https://www.gnu.org/licenses/>.
-}
module Serene.Value

import Serene.Core
import Serene.TT.Term

mutual
  public export
  record Env where
    constructor MkEnv
    ctx : List Value


  data Neutral
    = NVar Name
    | NApp Neutral Value

  ||| Semantic values produced by evaluation.
  |||
  ||| Shared between all backends. Values do not carry source metadata —
  ||| that belongs to Term.
  public export
  data Value
    = VU Nat
    | VConst Constant
    | VClosure Env Name Term

  public export
  Show Neutral where
    show (NVar n)   = n
    show (NApp f x) = "(\{show f} \{show x})"


  public export
  Show Value where
    show (VU i) = "(Universe \{show i})"
    show (VConst c) = show c
    show (VClosure _ n t) = "<closure \{n} (\{show t})>"
