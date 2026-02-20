-- Serene programming language
-- Copyright (C) 2019-2026 Sameer Rahmani <lxsameer@lxsameer.com>
--
-- This program is free software: you can redistribute it and/or modify
-- it under the terms of the GNU General Public License as published by
-- the Free Software Foundation, either version 3 of the License, or
-- (at your option) any later version.
--
-- This program is distributed in the hope that it will be useful,
-- but WITHOUT ANY WARRANTY; without even the implied warranty of
-- MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
-- GNU General Public License for more details.
--
-- You should have received a copy of the GNU General Public License
-- along with this program.  If not, see <https://www.gnu.org/licenses/>.
module Serene.Core.Result

import public Serene.Core.Error

public export
data Result a = Ok a | Err Error

Functor Result where
  map f (Ok a) = Ok $ f a
  map f (Err e) = Err e


Applicative Result where
  pure a = Ok a
  (Ok f) <*> r = map f r
  (Err e) <*> _ = Err e


Monad Result where
  (Ok a) >>= r = r a
  (Err e) >>= _ = Err e
