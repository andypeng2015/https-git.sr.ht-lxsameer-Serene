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
module Serene.HighLevel.MacroExpand

import Serene.Core.Metadata
import Serene.Core.Errors
import Serene.Core.Result
import Serene.Pipeline
import Serene.Reader
import Serene.HighLevel.Expr
import Serene.HighLevel.Env

%default total
-------------------------------------------------------------------------------
-- Built-in macros
-------------------------------------------------------------------------------

-- (defn binder clause...) → (def binder (fn clause...))
--
-- Examples:
--   (defn (: f (-> Nat Nat)) [x] x)
--   → (def (: f (-> Nat Nat)) (fn [x] x))
--
--   (defn (: f (-> Nat Nat Nat)) [Z n] n [n Z] n)
--   → (def (: f (-> Nat Nat Nat)) (fn [Z n] n [n Z] n))
defnTransform : Env -> List Syntax -> Result Syntax
defnTransform _ [] =
  failure absurdMetadata MalformedSpecialForm
    "(defn binder clause...) expects a binder and at least one clause"
defnTransform _ [binder] =
  failure (metadata binder) MalformedSpecialForm
    "(defn binder clause...) expects at least one clause after the binder"
defnTransform _ (binder :: rest) =
  let m = metadata binder
  in ok (SList m [SSymbol m "def", binder, SList m (SSymbol m "fn" :: rest)])

-------------------------------------------------------------------------------
-- Built-in environment
-------------------------------------------------------------------------------

||| The initial environment with built-in macros registered.
||| Use this as the starting `Env` for a compilation unit.
public export covering
builtinEnv : Env
builtinEnv = extend (mkName "defn") (BMacro absurdMetadata defnTransform) emptyEnv

-------------------------------------------------------------------------------
-- Expansion pass
-------------------------------------------------------------------------------

-- Expand a single top-level form.
-- If the head symbol names a `BMacro` in the env, call its transformer.
-- Otherwise pass the form through unchanged.
macroExpandForm : Env -> Syntax -> Result Syntax
macroExpandForm env s@(SList _ (SSymbol _ name :: args)) =
  case lookupBinding (mkName name) env of
    Just (BMacro _ f) => f env args
    _                 => ok s
macroExpandForm _ s = ok s

||| Expand all top-level forms in a single pass.
|||
||| The `Env` is read-only during expansion. To support `defmacro` (macros
||| that register further macros), this pass would need to thread the `Env`
||| as it processes each form — left for a future iteration.
public export
macroExpandPass : Env -> Pass (List Syntax) (List Syntax)
macroExpandPass env = MkPass (traverse (macroExpandForm env))
