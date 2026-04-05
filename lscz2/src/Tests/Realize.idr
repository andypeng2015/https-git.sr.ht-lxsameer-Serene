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
module Tests.Realize

import Tests.Core
import Data.IORef
import Data.SortedMap
import Data.List1

import Serene.Core
import Serene.Reader
import Serene.Graph
import Serene.TT.Term
import Serene.Value
import Serene.Compiler.Backend
import Serene.Compiler.Interpreter

%default covering


||| Helper: create a graph with a single node in the given state.
addTestNode : Graph -> Name -> NodeState -> IO ()
addTestNode g name st = do
  ref <- newIORef st
  modifyIORef g.nodes (insert name (MkNode ref Nothing))


realizeTests : List Test
realizeTests =
  [ test "realize returns value for a Checked literal node" $ do
      let term = Lit absurdMetadata (Str "hello")
          ty   = VLit (Str "String")
      g <- newGraph
      addTestNode g "x" (Checked term ty)
      result <- runResultIO (realize interpreter g "x")
      case result of
        Right (VLit (Str "hello"), _) => pure True
        Right (v, _) => do
          report $ putStrLn "\tunexpected value: \{show v}"
          pure False
        Left errs => do
          report $ putStrLn "\trealize failed: \{showErrors errs}"
          pure False

  , test "realize caches result in Evaluated state" $ do
      let term = Lit absurdMetadata (Str "cached")
          ty   = VLit (Str "String")
      g <- newGraph
      addTestNode g "y" (Checked term ty)
      _ <- runResultIO (realize interpreter g "y")
      m <- readIORef g.nodes
      case lookup "y" m of
        Nothing => do report $ putStrLn "\tnode not found"; pure False
        Just node => do
          st <- readIORef node.state
          case st of
            Evaluated _ _ => pure True
            _ => do report $ putStrLn "\texpected Evaluated, got: \{show st}"; pure False

  , test "realize detects cycles via BlackHole" $ do
      g <- newGraph
      addTestNode g "loop" BlackHole
      result <- runResultIO (realize interpreter g "loop")
      assertLeft result

  , test "realize fails on non-Checked node" $ do
      g <- newGraph
      addTestNode g "early" (AST (SSymbol absurdMetadata "x"))
      result <- runResultIO (realize interpreter g "early")
      assertLeft result

  , test "realize fails on unknown node" $ do
      g <- newGraph
      result <- runResultIO (realize interpreter g "nonexistent")
      assertLeft result
  ]


public export
tests : IO Bool
tests = suite "Serene.TT.Realize" realizeTests
