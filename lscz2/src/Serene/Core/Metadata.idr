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

-------------------------------------------------------------------------------
-- Location
-------------------------------------------------------------------------------

||| A source location: the line and column where a token starts,
||| plus the number of characters it spans.
public export
record Location where
  constructor At
  line : Int
  col  : Int
  len  : Int

public export
Eq Location where
  (At l1 c1 n1) == (At l2 c2 n2) = l1 == l2 && c1 == c2 && n1 == n2

public export
Ord Location where
  compare (At l1 c1 _) (At l2 c2 _) =
    case compare l1 l2 of
      EQ => compare c1 c2
      c  => c

public export
Show Location where
  show (At l c n) = "\{show l}:\{show c}+\{show n}"


||| Interface for types that carry a source location.
public export
interface HasLocation a where
  location : a -> Location

-------------------------------------------------------------------------------
-- Metadata
-------------------------------------------------------------------------------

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
  show (MkMetadata _ (At l c n)) = "\{show l}:\{show c}+\{show n}"

public export
HasMetadata Metadata where
  metadata = id

public export
HasLocation Metadata where
  location (MkMetadata _ l) = l

-------------------------------------------------------------------------------
-- Smart constructors / constants
-------------------------------------------------------------------------------

||| Smart constructor for 'Metadata'.
public export
metadataAt : String -> Int -> Int -> Int -> Metadata
metadataAt ns line col len = MkMetadata ns (At line col len)

||| Placeholder metadata for internal or impossible cases.
public export
absurdMetadata : Metadata
absurdMetadata = MkMetadata "serene.internals" (At 0 0 0)
