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

import Data.List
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

-------------------------------------------------------------------------------
-- Named pipelines
-------------------------------------------------------------------------------

-- read -> macroExpand -> lower (no scope check)
-- Env is passed through unchanged.
lowerPipeline : String -> Env -> Pass String (Env, String)
lowerPipeline ns env
  =  MkPass (read ns)
  |> macroExpandPass env
  |> lowerProgramPass
  |> MkPass (\decls => ok (env, show decls))

-- read -> macroExpand -> lower -> scopeCheck
-- Env grows as declarations are processed.
covering
checkPipeline : String -> Env -> Pass String (Env, String)
checkPipeline ns env
  =  MkPass (read ns)
  |> macroExpandPass env
  |> lowerProgramPass
  |> MkPass (\decls => map (\(e, ds) => (e, show ds)) (scopeCheckProgram env decls))

||| All available named pipelines.
public export
availablePipelines : List (String, String -> Env -> Pass String (Env, String))
availablePipelines =
  [ ("lower", lowerPipeline)
  , ("check", checkPipeline)
  ]

||| Look up a pipeline by name. Returns `Nothing` for unknown names.
public export
lookupPipeline : String -> Maybe (String -> Env -> Pass String (Env, String))
lookupPipeline = flip lookup availablePipelines

||| One REPL cycle using the named `ns` namespace and the given `Env`.
public export covering
scopeCheked : String -> Env -> Pass String (Env, String)
scopeCheked = checkPipeline
