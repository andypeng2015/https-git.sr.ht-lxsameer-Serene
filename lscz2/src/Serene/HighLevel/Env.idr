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
module Serene.HighLevel.Env

import Data.List

import Serene.Core.Metadata
import Serene.Core.Result
import Serene.Reader
import Serene.HighLevel.Expr

-- Note: %default total is intentionally omitted here.
-- `Binding` carries native macro functions of type `Env -> List Syntax -> Result Syntax`,
-- which places `Env` in a negative position via `Binding`. That is a genuine
-- occurrence that Idris2's strict-positivity check rejects. For a stage0
-- compiler this is acceptable.

-------------------------------------------------------------------------------
-- Type Decl
-------------------------------------------------------------------------------

||| A data type declaration.
|||
||| Holds the type constructor's name, its kind (the type of the type
||| constructor itself, e.g. `Type` for `Nat` or `(-> Type Type)` for `List`),
||| and the list of data constructors with their types.
public export
record TypeDecl where
  constructor MkTypeDecl
  tyName : Name
  kind   : Expr
  ctors  : List (Name, Expr)

public export covering
Show TypeDecl where
  show (MkTypeDecl n k cs) =
    "(def (: \{show n} \{show k}) (induction\{concatMap (\(cn, ct) => " [\{show cn} \{show ct}]") cs}))"

||| A top-level declaration in a Serene program.
|||
||| After macro expansion, all forms have been reduced to `def`.
||| Type definitions use the `(def (: name (data ...)))` surface form.
||| The `defn` macro, for example, rewrites to `DDef` before this stage.
public export
data Decl
  = DDef     Metadata Binder Expr
  | DDefType Metadata TypeDecl

public export
HasMetadata Decl where
  metadata (DDef     m _ _) = m
  metadata (DDefType m _)   = m

public export covering
Show Decl where
  show (DDef _ b body) = "(def \{show b} \{show body})"
  show (DDefType _ td) = show td


-------------------------------------------------------------------------------
-- Program
-------------------------------------------------------------------------------

||| A complete Serene program: an ordered sequence of top-level declarations.
|||
||| Top-level declarations are processed strictly left-to-right; later
||| declarations may refer to earlier ones but not vice versa.
public export
record Program where
  constructor MkProgram
  decls : List Decl

-------------------------------------------------------------------------------
-- Binding & Env
-------------------------------------------------------------------------------

mutual
  ||| A single top-level binding in the environment.
  |||
  ||| All four kinds of name (values, types, data constructors, native macros)
  ||| share one `bindings` list in `Env`, keyed by `Name`.
  public export
  data Binding
    = BDef     Expr Expr
    -- ^ Top-level value definition: (type, body)
    | BType    TypeDecl
    -- ^ Type constructor declaration
    | BDataCon Expr
    -- ^ Data constructor: its type annotation
    | BMacro   Metadata (Env -> List Syntax -> Result Syntax)
    -- ^ Macro: source location + transformer.
    --   The transformer receives the current `Env` at call time so it can
    --   look up definitions and invoke other macros.


  ||| The elaboration/macro-expansion environment.
  |||
  ||| Grows monotonically as top-level declarations are processed.
  ||| All names — values, types, data constructors, and native macros —
  ||| share a single `bindings` list. New entries shadow older ones (prepend).
  public export
  record Env where
    constructor MkEnv
    bindings : List (Name, Binding)

||| The empty environment.
public export
emptyEnv : Env
emptyEnv = MkEnv []

-------------------------------------------------------------------------------
-- Lookup
-------------------------------------------------------------------------------

||| Look up a binding by name. First match wins (most-recently-added shadows).
public export
lookupBinding : Name -> Env -> Maybe Binding
lookupBinding n env = map snd $ find (\(bn, _) => bn == n) env.bindings

-------------------------------------------------------------------------------
-- Extension
-------------------------------------------------------------------------------

||| Add a single binding to the environment.
||| New entries shadow older ones with the same name.
public export
extend : Name -> Binding -> Env -> Env
extend n b env = { bindings $= ((n, b) ::) } env

||| Add a type constructor declaration to the environment.
||| Also registers each data constructor as a `BDataCon` binding so that
||| constructor names are directly resolvable without searching `TypeDecl.ctors`.
||| New declarations shadow older ones with the same name.
public export
extendType : TypeDecl -> Env -> Env
extendType td env =
  let ctorEntries = map (\(cn, cty) => (cn, BDataCon cty)) td.ctors
      tyEntry     = (td.tyName, BType td)
  in { bindings $= ((tyEntry :: ctorEntries) ++) } env
