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


||| Helper: create a graph with a namespace containing a single node.
testGraph : Name -> NodeState -> IO Graph
testGraph name st = do
  ref <- newIORef st
  nsNodes <- newIORef (insert name (MkNode ref) empty)
  let ns = MkNS "test" nsNodes
  gNodes <- newIORef (insert "test" ns empty)
  pure (MkGraph gNodes)

||| Helper: create a graph with an empty namespace.
emptyTestGraph : IO Graph
emptyTestGraph = do
  nsNodes <- newIORef empty
  let ns = MkNS "test" nsNodes
  gNodes <- newIORef (insert "test" ns empty)
  pure (MkGraph gNodes)


realizeTests : List Test
realizeTests =
  [ test "realize returns value for a Checked literal node" $ do
      let term = Lit absurdMetadata (Str "hello")
          ty   = VLit (Str "String")
      g <- testGraph "x" (Checked term ty)
      result <- runResultIO (realize interpreter g "test" "x")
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
      g <- testGraph "y" (Checked term ty)
      _ <- runResultIO (realize interpreter g "test" "y")
      ns <- runResultIO (lookupNamespace g "test")
      case ns of
        Left _ => do report $ putStrLn "\tnamespace not found"; pure False
        Right ns' => do
          m <- readIORef ns'.nodes
          case lookup "y" m of
            Nothing => do report $ putStrLn "\tnode not found"; pure False
            Just node => do
              st <- readIORef node.state
              case st of
                Evaluated _ _ => pure True
                _ => do report $ putStrLn "\texpected Evaluated, got: \{show st}"; pure False

  , test "realize detects cycles via BlackHole" $ do
      g <- testGraph "loop" BlackHole
      result <- runResultIO (realize interpreter g "test" "loop")
      assertLeft result

  , test "realize fails on non-Checked node" $ do
      g <- testGraph "early" (AST (SSymbol absurdMetadata "x"))
      result <- runResultIO (realize interpreter g "test" "early")
      assertLeft result

  , test "realize fails on unknown node" $ do
      g <- emptyTestGraph
      result <- runResultIO (realize interpreter g "test" "nonexistent")
      assertLeft result
  ]


public export
tests : IO Bool
tests = suite "Serene.TT.Realize" realizeTests
