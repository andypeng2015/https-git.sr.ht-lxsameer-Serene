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


||| Helper: create a namespace containing a single node.
testNS : Name -> NodeState -> IO Namespace
testNS name st = do
  ref <- newIORef st
  nsNodes <- newIORef (insert name (MkNode ref) empty)
  pure (MkNS "test" nsNodes)

||| Helper: create an empty namespace.
emptyTestNS : IO Namespace
emptyTestNS = do
  nsNodes <- newIORef empty
  pure (MkNS "test" nsNodes)



realizeTests : List Test
realizeTests =
  [ test "realize returns value for a Checked literal node" $ do
      let term = Lit absurdMetadata (LitStr "hello")
          ty   = VLit (LitStr "String")
      ns <- testNS "x" (Checked term ty)
      result <- runResultIO (runGraphIO (realize interpreter "x") ns)
      case result of
        Right (VLit (LitStr "hello"), _) => pure True
        Right (v, _) => do
          report $ putStrLn "\tunexpected value: \{show v}"
          pure False
        Left errs => do
          report $ putStrLn "\trealize failed: \{showErrors errs}"
          pure False

  , test "realize caches result in Evaluated state" $ do
      let term = Lit absurdMetadata (LitStr "cached")
          ty   = VLit (LitStr "String")
      ns <- testNS "y" (Checked term ty)
      _ <- runResultIO (runGraphIO (realize interpreter "y") ns)
      m <- readIORef ns.nodes
      case lookup "y" m of
        Nothing => do report $ putStrLn "\tnode not found"; pure False
        Just node => do
          st <- readIORef node.state
          case st of
            Evaluated _ _ => pure True
            _ => do report $ putStrLn "\texpected Evaluated, got: \{show st}"; pure False

  , test "realize detects cycles via BlackHole" $ do
      ns <- testNS "loop" BlackHole
      result <- runResultIO (runGraphIO (realize interpreter "loop") ns)
      assertLeft result

  , test "realize fails on non-Checked node" $ do
      ns <- testNS "early" (AST (SSymbol absurdMetadata "x"))
      result <- runResultIO (runGraphIO (realize interpreter "early") ns)
      assertLeft result

  , test "realize fails on unknown node" $ do
      ns <- emptyTestNS
      result <- runResultIO (runGraphIO (realize interpreter "nonexistent") ns)
      assertLeft result
  ]


public export
tests : IO Bool
tests = suite "Serene.TT.Realize" realizeTests
