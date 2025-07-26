{-# LANGUAGE DataKinds #-}
{-# LANGUAGE ImportQualifiedPost #-}
-- Since monad transformers classes have functional dependency
-- this is safe
{-# LANGUAGE UndecidableInstances #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable

This module provides the machinery for pure Error handling via a wrapper
around Serene`s 'ErrorList' and 'Either' monad. It defines a monad transformer
'ResultT' and convenience functions for constructing and working with error results.

== Usage Examples

Basic usage with the 'Result' type:

@
import Serene.Result

-- Creating success values
successValue :: Result Int
successValue = ok 42

-- Creating failure values
failureValue :: Result Int
failureValue = failure someMetadata TypeError "Invalid input"

example :: Result Int
example = do
  x <- ok 5
  y <- ok 10
  pure (x + y)

failureExample :: Result Int
failureExample = failure dummyMetadata ValidationError "Invalid input"
@

-- Pattern matching on results
handleResult :: Result Int -> String
handleResult r = case runResult r of
  Right value -> "Success: " ++ show value
  Left errors -> "Errors: " ++ show errors
@

Applicative error accumulation:

@
validateUser :: UserData -> Result User
validateUser userData = User
  \<$\> validateName (userName userData)
  \<*\> validateEmail (userEmail userData)
  \<*\> validateAge (userAge userData)
@

Using 'ResultT' in IO:

@
import Serene.Result

exampleIO :: ResultIO String
exampleIO = do
  liftIO $ putStrLn "Running..."
  ok "done"
@

Monadic short-circuiting:

@
processData :: InputData -> ResultIO ProcessedData
processData input = do
  validated <- validateInput input
  normalized <- normalizeData validated
  enriched <- enrichData normalized
  return enriched
@
-}
module Serene.Result (
  module Serene.Errors,

  -- * Core Types
  ResultT (..),
  Result,
  ResultIO,

  -- * Creating Results
  failureT,
  failure,
  okT,
  ok,

  -- * Special Error Constructors
  absurd,
  todo,

  -- * Utility Functions
  mapResults,
  runResult,
) where

import Serene.Errors
import Serene.Metadata
import Prelude hiding (absurd)


{- | A monad transformer that encapsulates computations which may fail with
a list of errors. The transformer wraps a computation of type @m (Either ErrorList a)@,
where @ErrorList@ represents a non-empty list of errors.

The 'ResultT' transformer provides:

* __Functor__: Maps over successful values, preserving errors
* __Applicative__: Accumulates errors from multiple computations
* __Monad__: Short-circuits on the first error encountered
* __MonadTrans__: Lifts computations from the underlying monad
* __MonadReader__, __MonadIO__: Provides instances for common monad classes

The key distinction is in the 'Applicative' instance, which accumulates errors
rather than short-circuiting, making it suitable for validation scenarios
where you want to collect all validation errors at once, or collect errors that
are related to each other.
.
-}
newtype ResultT m a = ResultT
  { -- | Extract the underlying computation from the 'ResultT' wrapper.
    -- This gives you direct access to the @m (Either ErrorList a)@ computation.
    runResultT :: m (Either ErrorList a)
  }


instance (Functor m) => Functor (ResultT m) where
  -- Use fmap of inner Either
  fmap f (ResultT {runResultT = r}) = ResultT $ fmap (fmap f) r


instance (Monad m) => Applicative (ResultT m) where
  pure = ResultT . pure . Right


  -- Applies a function wrapped in 'ResultT' to a value wrapped in 'ResultT'.
  -- This instance __accumulates errors__ rather than short-circuiting:
  --
  -- If both computations succeed, applies the function to the value
  -- If one computation fails, returns that error
  -- If both computations fail, concatenates the errors using 'concatErrors'
  --
  -- This behavior makes 'ResultT' suitable for validation scenarios where
  -- you want to collect all validation errors at once.
  (ResultT {runResultT = f}) <*> (ResultT {runResultT = r}) = ResultT $ do
    f' <- f
    r' <- r
    case f' of
      Right g -> pure $ fmap g r'
      Left e -> case r' of
        Left e' -> pure $ Left $ concatErrors e e'
        _otherwise -> pure $ Left e


instance (Monad m) => Monad (ResultT m) where
  return = pure
  ResultT ma >>= f = ResultT $ do
    ea <- ma
    case ea of
      Left e -> return $ Left e
      Right a -> runResultT (f a)


instance MonadTrans ResultT where
  lift ma =
    ResultT $ do
      a <- ma
      pure . Right $ a


instance (MonadReader r m) => MonadReader r (ResultT m) where
  ask = lift ask
  local f = ResultT . (local f) . runResultT


instance (MonadIO m) => MonadIO (ResultT m) where
  liftIO = lift . liftIO
  {-# INLINE liftIO #-}


{- | A specialized version of 'ResultT' that uses 'Identity' as the underlying monad.
This is equivalent to @Either ErrorList a@ but provides a consistent interface
with the transformer version.

Use this type when you don't need the full power of a monad transformer
and are working with pure computations that may fail.
-}
type Result a = ResultT Identity a


{- | A specialized version of 'ResultT' that uses 'IO' as the underlying monad.
This is convenient for computations that may perform IO operations and may fail.

Common use cases include file operations, network requests, and other
side-effectful computations that need error handling.
-}
type ResultIO a = ResultT IO a


{- | Extracts the result from a pure 'Result' computation.
This unwraps both the 'Identity' monad and the 'ResultT' transformer,
giving you the underlying @Either ErrorList a@.

==== __Examples__

@
>>> runResult (ok 42)
Right 42

>>> runResult (failure meta TypeError "error")
Left (Error meta TypeError "error" :| [])
@
-}
runResult :: Result a -> Either ErrorList a
runResult = runIdentity . runResultT


{- | Creates a failure value in a 'ResultT' context with the specified metadata,
error type, and message.

==== __Parameters__

* @m@: Metadata providing context about where the error occurred
* @t@: The type/category of the error (see 'ErrorType')
* @msg@: A descriptive error message

==== __Examples__

@
validateAge :: Int -> ResultIO Int
validateAge age
  | age < 0 = failureT metadata ValidationError "Age cannot be negative"
  | age > 150 = failureT metadata ValidationError "Age seems unrealistic"
  | otherwise = okT age
@
-}
failureT :: (Monad t, HasMetadata m) => m -> ErrorType -> Text -> ResultT t a
failureT m t msg = ResultT . return $ Left $ err :| []
  where
    err = Error m t msg


{- | Creates a failure value in a pure 'Result' context with the specified metadata,
error type, and message.

This is the pure version of 'failureT', suitable for computations that don't
need to perform effects in an underlying monad.

==== __Examples__

@
validateEmail :: Text -> Result Text
validateEmail email
  | T.null email = failure metadata ValidationError "Email cannot be empty"
  | not (T.isInfixOf "@" email) = failure metadata ValidationError "Invalid email format"
  | otherwise = ok email
@
-}
failure :: (HasMetadata m) => m -> ErrorType -> Text -> Result a
failure m t msg = ResultT . pure $ Left $ err :| []
  where
    err = Error m t msg


{- | Creates a success value in a 'ResultT' context.
This is an alias for 'return' with an inlined implementation for efficiency.

Use this when you want to explicitly indicate that you're creating a
successful result in a transformer context.

==== __Examples__

@
processValidInput :: ValidInput -> ResultIO ProcessedData
processValidInput input = do
  processed <- liftIO $ heavyComputation input
  okT processed
@
-}
okT :: (Monad m) => a -> ResultT m a
okT = return
{-# INLINE okT #-}


{- | Creates a success value in a pure 'Result' context.
This is an alias for 'pure' with an inlined implementation for efficiency.

==== __Examples__

@
parseNumber :: Text -> Result Int
parseNumber txt = case readMaybe (T.unpack txt) of
  Just n -> ok n
  Nothing -> failure metadata ParseError "Invalid number format"
@
-}
ok :: a -> Result a
ok = pure
{-# INLINE ok #-}


{- | Creates an "absurd" error indicating that something that should never happen
has occurred. This is useful for marking impossible code paths or handling
cases that represent programmer errors.

The error is created with type 'Absurd' and a standard message indicating
the impossibility of the situation.

==== __Examples__

@
handleEnum :: MyEnum -> Result Text
handleEnum Value1 = ok "first"
handleEnum Value2 = ok "second"
handleEnum Value3 = ok "third"
-- This case should never be reached if MyEnum is complete
handleEnum _ = absurd metadata
@
-}
absurd :: (HasMetadata m) => m -> Result a
absurd m = failure m Absurd "This should never happens."


{- | Creates a TODO error with a custom message. This is useful during development
to mark unimplemented functionality while still maintaining type safety.

The error is created with type 'TODO' and the provided message.

==== __Examples__

@
complexAlgorithm :: InputData -> Result OutputData
complexAlgorithm _input = todo metadata "Implement the sophisticated algorithm"

handleSpecialCase :: SpecialInput -> Result SpecialOutput
handleSpecialCase _special = todo metadata "Handle edge case for special inputs"
@
-}
todo :: (HasMetadata m) => m -> Text -> Result a
todo m = failure m TODO


{- | Maps a function that returns a 'Result' over a list of values, collecting
all results. This is equivalent to 'mapM' but with a more descriptive name
for the 'Result' context.

If any of the function applications fail, the entire computation fails.
In 'Applicative' contexts, this would accumulate errors, but since this
uses the 'Monad' instance via 'mapM', it short-circuits on the first error.

==== __Examples__

@
validateUsers :: [UserData] -> Result [User]
validateUsers = mapResults validateUser

parseNumbers :: [Text] -> Result [Int]
parseNumbers = mapResults parseNumber
@

If you need error accumulation instead of short-circuiting, consider using
'traverse' with the 'Applicative' interface:

@
validateUsersAccumulating :: [UserData] -> Result [User]
validateUsersAccumulating = traverse validateUser
@
-}
mapResults :: (a -> Result b) -> [a] -> Result [b]
mapResults = mapM
{-# INLINE mapResults #-}
