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
module Serene.Core.Result

import Serene.Core.Errors
import Serene.Core.Metadata

import Data.List1

%default total


-------------------------------------------------------------------------------
--- Identity Type
-- Note: Idris2's Identity monad is a type level function and using
-- it in MonadResult cased trouble when using `Result a` in a record
-- type. The type checker requires a concerete data contructor.
-- That's why we make ourown identity
-------------------------------------------------------------------------------
public export
record Identity a where
  constructor Id
  runIdentity : a

public export
Functor Identity where
  map f (Id x) = Id (f x)

public export
Applicative Identity where
  pure = Id
  (Id f) <*> (Id x) = Id (f x)

public export
Monad Identity where
  (Id x) >>= f = f x

-------------------------------------------------------------------------------
--- MonadResult interface
-------------------------------------------------------------------------------
||| Abstraction over monad transformers that can express pure failure
||| or success.
|||
||| The functional dependency `| m` records that the choice of inner
||| monad `m` uniquely determines the transformer `r`. Note: Like `| m -> r` in
||| haskell.
public export
interface Monad m => MonadResult (r : (Type -> Type) -> Type -> Type) m where
  failure : HasMetadata md => md -> ErrorType -> String -> r m a
  ok : a -> r m a

-------------------------------------------------------------------------------
--- ResultT
-------------------------------------------------------------------------------
||| A monad transformer whose inner computation may fail with a
||| non-empty list of errors.
public export
record ResultT (m : Type -> Type) (a : Type) where
  constructor MkResultT
  runResultT : m (Either ErrorList a)

public export
Functor m => Functor (ResultT m) where
  map f (MkResultT r) = MkResultT (map (map f) r)

-- Applicative —> error-accumulating
public export
Monad m => Applicative (ResultT m) where
  pure x = MkResultT (pure (Right x))
  (MkResultT f) <*> (MkResultT r) = MkResultT $ do
    f' <- f
    r' <- r
    case f' of
      Right g => pure (map g r')
      Left e  => case r' of
        Left e' => pure (Left (concatErrors e e'))
        _       => pure (Left e)

public export
Monad m => Monad (ResultT m) where
  (MkResultT ma) >>= f = MkResultT $ do
    ea <- ma
    case ea of
      Left e  => pure (Left e)
      Right a => runResultT (f a)

||| Lift a computation from the inner monad into 'ResultT'.
public export
lift : Monad m => m a -> ResultT m a
lift ma = MkResultT (map Right ma)


public export
HasIO m => HasIO (ResultT m) where
  liftIO io = MkResultT (map Right (liftIO io))

-- MonadResult instance for ResultT
public export
Monad m => MonadResult ResultT m where
  failure md t msg = MkResultT $ pure $ Left $ MkError md t msg ::: []
  ok = pure

-------------------------------------------------------------------------------
--- Type aliases
-------------------------------------------------------------------------------
||| A pure result computation backed by the 'Identity' monad.
||| Equivalent to `Either ErrorList a`, but with a uniform interface.
public export
Result : Type -> Type
Result a = ResultT Identity a

||| A result computation that may also perform 'IO'.
public export
ResultIO : Type -> Type
ResultIO a = ResultT IO a

{--- Helpers ---}
||| Unwrap a pure 'Result', yielding `Either ErrorList a`.
public export
runResult : Result a -> Either ErrorList a
runResult = runIdentity . runResultT

||| Run a 'ResultIO' computation, returning the result inside 'IO'.
public export
runResultIO : ResultIO a -> IO (Either ErrorList a)
runResultIO = runResultT

||| Produce an 'Absurd' error annotated with a source file and line.
public export
absurdResult : HasMetadata md => Monad m => md -> ResultT m a
absurdResult m = failure m Absurd "This should never happen."

||| Mark an unimplemented branch with a 'TODO' error.
public export
todo : HasMetadata md => Monad m => md -> String -> ResultT m a
todo m msg = failure m TODO msg

-------------------------------------------------------------------------------
--- Transformers
-------------------------------------------------------------------------------
||| Transform the inner monad of a 'ResultT' from `m` to `n`.
|||
||| Instantiate this interface for each pair of monads you need to
||| convert between.  The built-in instance handles the common
||| `Result` → `ResultIO` case.
|||
||| ```idris
||| liftToIO : Result a -> ResultIO a
||| liftToIO = transform
||| ```
public export
interface (Monad m, Monad n) => TransformResult m n where
  transform : ResultT m a -> ResultT n a

public export
TransformResult Identity IO where
  transform (MkResultT idm) = MkResultT (pure (runIdentity idm))
