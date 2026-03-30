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

||| One REPL cycle: read -> macroExpand -> lower -> scopeCheck.
|||
||| Uses the given `Env` for both macro expansion and scope checking, and
||| returns the updated `Env` alongside the pretty-printed output so the
||| caller can thread it into the next cycle.
public export covering
scopeCheked : String -> Env -> Pass String (Env, String)
scopeCheked ns env
  =  MkPass (read ns)
  |> macroExpandPass env
  |> lowerProgramPass
  |> MkPass (\decls => map (\(e, ds) => (e, show ds)) (scopeCheckProgram env decls))
