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
module Serene.Compiler.Pipelines

import Serene.Core
import Serene.Core.Result
import Serene.Pipeline
import Serene.Reader
import Serene.HighLevel.Env
import Serene.HighLevel.Passes
import Serene.HighLevel.MacroExpand
import Serene.HighLevel.ScopeCheck

%hide Prelude.Ops.infixl.(|>)

||| Render any showable value as a `String`.
public export
printPass : Show a => Pass a String
printPass = MkPass (ok . show)

-------------------------------------------------------------------------------
-- REPL pipeline
-------------------------------------------------------------------------------

||| read -> macroExpand -> lower -> scopeCheck -> show
|||
||| Accepts a raw source string and returns a pretty-printed representation
||| of the scope-checked declarations, or an error.
public export covering
scopeCheked : String -> Pass String String
scopeCheked ns
  =  MkPass (read ns)
  |> macroExpandPass builtinEnv
  |> lowerProgramPass
  |> MkPass (\decls => map snd (scopeCheckProgram builtinEnv decls))
  |> printPass
