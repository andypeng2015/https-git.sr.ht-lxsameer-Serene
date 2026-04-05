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
module Serene.TT.Term

import Data.List

import Serene.Core


public export
data Literal
  = Str String

public export
Show Literal where
  show (Str s) = s


||| Core TT Term type.
public export
data Term
  = Lit Metadata Literal



public export
HasMetadata Term where
  metadata (Lit m _) = m


public export
Show Term where
  show (Lit _ l) = show l
