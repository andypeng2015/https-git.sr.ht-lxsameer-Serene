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
module Serene.TT.Checker

import Data.IORef

import Serene.TT.Term
import Serene.TT.Monad
import Serene.Graph
import Serene.Core
import Serene.Value


-------------------------------------------------------------------------------
-- NbE and Bidirectional type checker
-------------------------------------------------------------------------------
constType : Constant -> Value
constType (I _)    = VConst (PrT IntType)
constType (I8 _)   = VConst (PrT Int8Type)
constType (I16 _)  = VConst (PrT Int16Type)
constType (I32 _)  = VConst (PrT Int32Type)
constType (I64 _)  = VConst (PrT Int64Type)
constType (B8 _)   = VConst (PrT Bits8Type)
constType (B16 _)  = VConst (PrT Bits16Type)
constType (B32 _)  = VConst (PrT Bits32Type)
constType (B64 _)  = VConst (PrT Bits64Type)
constType (Str _)  = VConst (PrT StringType)
constType (Ch _)   = VConst (PrT CharType)
constType (Db _)   = VConst (PrT DoubleType)
constType (PrT _)  = VU 0 -- primitive types live in Universe 0
constType WorldVal = VConst (PrT WorldType)

-- read_back : Nat -> Value -> GraphIO Term
-- read_back lvl v = ?quote

mutual
  infer : Term -> TC Value
  infer (Const m c) = pure $ constType c
  infer (Var m str) = ?infer_var
  infer (Lam m str y z) = ?infer_lam
  infer (Pi m str y z) = ?infer_pi
  infer (App m y z) = ?infer_app
  infer (Ann m y z) = ?infer_ann
  infer (Let m str y z w) = ?infer_let
  infer (U m k) = ?infer_u
  infer (MetaVar m str) = ?infer_meta


  check : Term -> Value -> TC ()
  check tm ty = ?check_

||| Substitute all solved metavariables in a term.
zonk : Term -> GraphIO Term
zonk tm = ?zonk_

-------------------------------------------------------------------------------
-- Node driver
-------------------------------------------------------------------------------

||| Demand driven type checking of a named node.
|||
||| The global context (all elaborated/checked terms) is the namespace
||| itself, accessed implicitly through `GraphIO`. The local `Env` starts
||| empty because top-level nodes have no enclosing binders. When `infer`
||| encounters a global `Var`, it calls back into `checkTopLevel` via the
||| namespace to demand drive that dependency.
|||
||| State machine:
|||   Checked / Evaluated -> return cached (term, type)
|||   Elaborated          -> set BlackHole, infer, set Checked, return
|||   BlackHole           -> CyclicDependency error
|||   _                   -> NotReady error
export
checkTopLevel : Name -> GraphIO (Term, Value)
checkTopLevel name = MkGraphIO $ \ns => do
  node <- lookupNode ns name
  st   <- liftIO $ readIORef node.state
  case st of
    Checked t ty   => ok (t, ty)
    Evaluated _ ty => ok (!(liftIO $ readIORef node.state) |> ?evToChecked)

    Elaborated term => do
      liftIO $ writeIORef node.state BlackHole
      ty <- runGraphIO (runTC (infer term) (MkEnv [])) ns
      term' <- runGraphIO (zonk term) ns
      liftIO $ writeIORef node.state (Checked term' ty)
      ok (term', ty)

    BlackHole =>
      failure absurdMetadata CyclicDependency
        "Cyclic dependency detected while checking '\{name}'"

    _ =>
      failure absurdMetadata NotReady
        "Node '\{name}' is not yet elaborated (state: \{show st})"
