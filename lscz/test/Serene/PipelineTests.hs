{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2026,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  experimental
Portability :  portable
-}
module Serene.PipelineTests where

import Control.Monad.IO.Class (liftIO)
import Serene.Core
import Serene.CoreTT.Expression qualified as CoreTT
import Serene.HighLevel (elaboratePass)
import Serene.HighLevel.Expression
import Serene.Metadata
import Serene.Pipeline
import Test.Tasty
import Test.Tasty.HUnit


passA :: Pass Int Text
passA = makePass show


passB :: Pass Text Text
passB = makePass (<> "!!")


passC :: PassT Text IO Text
passC = Pass $ \a -> return a


pipelineTests :: TestTree
pipelineTests =
  testGroup
    "PassT"
    [ testCase "runPass" $
        let a = runResult $ runPass passA 4
         in case a of
              Right x -> x @=? "4"
              _otherwise -> assertFailure "Should not happen",
      testCase "Pass composition with the same inner monad" $
        let comp = passA |> passB
         in case runResult $ runPass comp 4 of
              Right x -> x @=? "4!!"
              _otherwise -> assertFailure "Should not happen",
      testCase "Pass composition with different inner monads" $
        let comp = passA |> passB |>> passC
         in do
              v <- runResultIO $ runPass comp 4
              case v of
                Right x -> x @=? "4!!"
                _otherwise -> assertFailure "Should not happen",
      testCase "tapPass observes values without changing pipeline output" $ do
        seen <- newIORef ([] :: [Text])
        let passAIO :: PassT Int IO Text
            passAIO = Pass $ \a -> ok (show a)
            passBIO :: PassT Text IO Text
            passBIO = Pass $ \t -> ok (t <> "!!")
            tap = tapPass $ \x -> do
              liftIO $ modifyIORef' seen (<> [x])
              ok ()
            comp = passAIO |> tap |> passBIO
        v <- runResultIO $ runPass comp 4
        case v of
          Right x -> x @=? "4!!"
          _otherwise -> assertFailure "Should not happen"
        values <- readIORef seen
        values @=? ["4"],
      testCase "traceTapPass keeps output unchanged" $
        let comp = passA |> traceTapPass id |> passB
         in case runResult $ runPass comp 4 of
              Right x -> x @=? "4!!"
              _otherwise -> assertFailure "Should not happen",
      testCase "Elaborate high-level serene into CoreTT" $
        let exprs = [EApp absurdMetadata (EAtom absurdMetadata (Atom "pair")) [EAtom absurdMetadata (Atom "0"), EAtom absurdMetadata (Atom "1")]]
         in case runResult $ runPass elaboratePass exprs of
              Right [tm] -> tm @=? CoreTT.Pair absurdMetadata (CoreTT.Var absurdMetadata 0) (CoreTT.Var absurdMetadata 1)
              Right _ -> assertFailure "Expected a single elaborated term"
              Left _ -> assertFailure "Expected successful elaboration"
    ]
