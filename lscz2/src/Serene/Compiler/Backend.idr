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
module Serene.Compiler.Backend

import Data.IORef

import Serene.Core
import Serene.TT.Term
import Serene.TT.Checker
import Serene.TT.Monad
import Serene.Value
import Serene.Graph

%default covering


||| A pluggable evaluation backend.
|||
||| The backend receives a type-checked Term and produces a Value.
||| It runs in `GraphIO` so it can access the current namespace
||| (e.g. to call `realize` on dependencies).
||| The `eval` function must NOT manage node state transitions —
||| that is the responsibility of `realize`.
public export
record Backend where
  constructor MkBackend
  name : String
  eval : Term -> TC Value
  readBack : Nat -> Value -> TC Term


||| Demand driven evaluation of a named node within a namespace.
|||
||| State machine:
|||   Evaluated  -> return cached value (cache hit)
|||   Checked    -> set BlackHole, call backend eval, set Evaluated, return
|||   Elaborated -> call checkTopLevel, then retry
|||   BlackHole  -> CyclicDependency error
|||   _          -> NotReady error (node hasn't reached Elaborated stage)
|||
||| The backend's `eval` function may call `realize` recursively for
||| dependencies; the BlackHole state prevents infinite loops.
export
realize : Backend -> Name -> GraphIO (Value, Value)
realize backend name = MkGraphIO $ \ns => do
  node <- lookupNode ns name
  st   <- liftIO $ readIORef node.state
  case st of
    Evaluated val ty => ok (val, ty)

    Checked term ty => do
      liftIO $ writeIORef node.state BlackHole
      let tc = runTC (backend.eval term) $ MkEnv []
      val <- runGraphIO tc ns
      liftIO $ writeIORef node.state (Evaluated val ty)
      ok (val, ty)

    Elaborated _ => do
      _ <- runGraphIO (checkTopLevel name) ns
      runGraphIO (realize backend name) ns

    BlackHole =>
      failure absurdMetadata CyclicDependency
        "Cyclic dependency detected while realizing '\{name}'"

    _ =>
      failure absurdMetadata NotReady
        "Node '\{name}' is not yet elaborated (state: \{show st})"
