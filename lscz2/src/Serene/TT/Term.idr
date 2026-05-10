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
import Data.Nat

import Serene.Core

public export
Level : Type
Level = Nat

public export
data PrimType
  = IntType
  | Int8Type
  | Int16Type
  | Int32Type
  | Int64Type
  | Bits8Type -- Just unsigned bits
  | Bits16Type
  | Bits32Type
  | Bits64Type
  | StringType
  | CharType
  | DoubleType
  | WorldType

public export
Show PrimType where
  show IntType = "Int"
  show Int8Type = "I8"
  show Int16Type = "I16"
  show Int32Type = "I32"
  show Int64Type = "I64"
  show Bits8Type = "B8"
  show Bits16Type = "B16"
  show Bits32Type = "B32"
  show Bits64Type = "B64"
  show StringType = "String"
  show CharType = "Char"
  show DoubleType = "Double"
  show WorldType = "%World"

public export
data Constant
  = I   Int
  | I8  Int8
  | I16 Int16
  | I32 Int32
  | I64 Int64
  | B8  Bits8
  | B16 Bits16
  | B32 Bits32
  | B64 Bits64
  | Str String
  | Ch  Char
  | Db  Double
  | PrT PrimType  -- primitive type AS a constant value
  | WorldVal      -- the IO token

public export
Show Constant where
  show (I i) = show i
  show (I8 i) = show i
  show (I16 i) = show i
  show (I32 i) = show i
  show (I64 i) = show i
  show (B8 m) = show m
  show (B16 m) = show m
  show (B32 m) = show m
  show (B64 m) = show m
  show (Str str) = show str
  show (Ch c) = show c
  show (Db dbl) = show dbl
  show (PrT x) = show x
  show WorldVal = "%MkWorld"


||| Core TT Term type.
public export
data Term
  = Const Metadata Constant
  | Var Metadata Name
  | Lam Metadata Name Term Term
  -- ^ binder name, binder type, body
  | Pi  Metadata Name Term Term
  -- ^ binder name, domain type, codomain
  | App Metadata Term Term
  | Ann Metadata Term Term
  | Let Metadata Name Term Term Term
  -- ^ binder name, binder type, value, body
  | U       Metadata Level
  | MetaVar Metadata Name



public export
HasMetadata Term where
  metadata (Const m _)     = m
  metadata (Var m _)     = m
  metadata (Lam m _ _ _) = m
  metadata (Pi  m _ _ _) = m
  metadata (App m _ _)     = m
  metadata (Ann m _ _)     = m
  metadata (Let m _ _ _ _) = m
  metadata (U   m _)       = m
  metadata (MetaVar m _)   = m


%default covering

showTerm : Term -> String
showTerm (Const _ c)        = show c
showTerm (Var _ n)        = n
showTerm (Lam _ n ty b)   = "(λ [(: \{n} \{showTerm ty})] \{showTerm b})"
showTerm (Pi  _ n a b)    = "(∀ [(: \{n} \{showTerm a})] \{showTerm b})"
showTerm (App _ f x)      = "(\{showTerm f} \{showTerm x})"
showTerm (Ann _ e ty)     = "(: \{showTerm e} \{showTerm ty})"
showTerm (Let _ n ty v b) = "(let [(: \{n} \{showTerm ty}) \{showTerm v}] \{showTerm b})"
showTerm (U _ l)          = "(universe \{show l})"
showTerm (MetaVar _ n)    = "?\{n}"

public export covering
Show Term where
  show = showTerm
