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
module Serene.TT.Monad

import Serene.Value
import Serene.Graph
import Serene.Core

-------------------------------------------------------------------------------
-- Type Checker Monad
-------------------------------------------------------------------------------
public export
record TC a where
  constructor MkTC
  runTC : Env -> GraphIO a

export
Functor TC where
  map f a = MkTC $ \env => do
    res <- runTC a env
    pure $ f res

export
Applicative TC where
  pure a = MkTC $ \env => pure a
  gf <*> ga = MkTC $ \env => do
    f <- runTC gf env
    x <- runTC ga env
    pure $ f x

export
Monad TC where
  ga >>= f = MkTC $ \env => do
    a <- runTC ga env
    runTC (f a) env
