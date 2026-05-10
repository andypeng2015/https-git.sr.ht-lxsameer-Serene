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
module Serene.Compiler.Interpreter

import Serene.Core
import Serene.TT.Term
import Serene.TT.Monad
import Serene.Value
import Serene.Compiler.Backend
import Serene.Graph

%default covering


||| Evaluate a Term to a Value by direct interpretation.
|||
||| Currently handles only constants because that is all Term can express.
||| Grows clause by clause as Term gains constructors.
evalTerm : Term -> TC Value
evalTerm (Const _ c) = pure (VConst c)
evalTerm _ = MkTC $ \_ => MkGraphIO $ \_ => failure absurdMetadata TODO "not implemented"

||| Read back a Value to a Term.
readBackTerm : Nat -> Value -> TC Term
readBackTerm lvl v = MkTC $ \_ => MkGraphIO $ \_ => failure absurdMetadata TODO "readBack not implemented"

||| The interpreter backend.
export
interpreter : Backend
interpreter = MkBackend "interpreter" evalTerm readBackTerm
