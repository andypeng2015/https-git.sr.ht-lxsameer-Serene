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
data Literal
  = LitInt Integer
  | LitStr String
  | LitFloat Double

public export
Show Literal where
  show (LitInt n)   = show n
  show (LitStr s)   = show s
  show (LitFloat d) = show d


||| Core TT Term type.
public export
data Term
  = Lit Metadata Literal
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
  metadata (Lit m _)     = m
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
showTerm (Lit _ l)        = show l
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
