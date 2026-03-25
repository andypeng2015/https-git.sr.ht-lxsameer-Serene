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
module Serene.Core.Metadata

%default total

-- ------------------------------------------------------------------ --
-- Location
-- ------------------------------------------------------------------ --

||| A source location represented as a start offset and a span length.
public export
data Location = At Int Int

public export
Eq Location where
  (At s1 l1) == (At s2 l2) = s1 == s2 && l1 == l2

public export
Ord Location where
  compare (At s1 l1) (At s2 l2) =
    case compare s1 s2 of
      EQ => compare l1 l2
      c  => c

public export
Show Location where
  show (At s l) = "\{show s}:\{show l}"


||| Interface for types that carry a source location.
public export
interface HasLocation a where
  location : a -> Location

-- ------------------------------------------------------------------ --
-- Metadata
-- ------------------------------------------------------------------ --

public export
record Metadata where
  constructor MkMetadata
  namespace_ : String
  loc        : Location

||| Interface for types that carry metadata.
public export
interface HasMetadata a where
  metadata : a -> Metadata

public export
Eq Metadata where
  (MkMetadata ns1 l1) == (MkMetadata ns2 l2) = ns1 == ns2 && l1 == l2

public export
Ord Metadata where
  compare (MkMetadata ns1 l1) (MkMetadata ns2 l2) =
    case compare ns1 ns2 of
      EQ => compare l1 l2
      c  => c

public export
Show Metadata where
  show (MkMetadata _ (At l c)) = "\{show l}:\{show c}"

public export
HasMetadata Metadata where
  metadata = id

public export
HasLocation Metadata where
  location (MkMetadata _ l) = l

-- ------------------------------------------------------------------ --
-- Smart constructors / constants
-- ------------------------------------------------------------------ --

||| Smart constructor for 'Metadata'.
public export
metadataAt : String -> Int -> Int -> Metadata
metadataAt ns pos len = MkMetadata ns (At pos len)

||| Placeholder metadata for internal or impossible cases.
public export
absurdMetadata : Metadata
absurdMetadata = MkMetadata "serene.internals" (At 0 0)
