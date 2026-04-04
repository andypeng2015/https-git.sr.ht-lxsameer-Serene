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
import Serene.HighLevel.Expression as HL
import Serene.HighLevel.Passes
import Serene.HighLevel.ScopeCheck
import Serene.Graph
import Serene.Graph.Force
import Serene.TT.Expression
import Serene.TT.Value
import Serene.TT.Eval
import Serene.TT.Check
import Serene.TT.Pretty

%hide Prelude.Ops.infixl.(|>)



||| Parse source text into a list of Syntax nodes.
public export
readPass : String -> Pass String (List Syntax)
readPass ns = MkPass (read ns)


||| Render any showable value as a `String`.
public export
printPass : Show a => Pass a String
printPass = MkPass (ok . show)

public export
readerPipeline : String -> Graph -> Pass String (Graph, String)
readerPipeline ns g
  =  MkPass (read ns)
  |> MkPass (\stxs => ok (g, show stxs))


||| All available named pipelines.
public export
availablePipelines : List (String, String -> Graph -> Pass String (Graph, String))
availablePipelines =
  [ ("reader", readerPipeline)
  ]


||| Look up a pipeline by name.
public export
lookupPipeline : String -> Maybe (String -> Graph -> Pass String (Graph, String))
lookupPipeline = flip lookup availablePipelines
