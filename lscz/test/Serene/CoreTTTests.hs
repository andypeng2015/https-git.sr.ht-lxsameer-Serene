module Serene.CoreTTTests where

import Serene.CoreTT.Expression
import Serene.Metadata
import Serene.Result
import Test.Tasty
import Test.Tasty.HUnit


coreTTTests :: TestTree
coreTTTests =
  testGroup
    "CoreTT"
    [ testCase "infer identity type" $ do
        let idTy = Pi absurdMetadata (Universe absurdMetadata 0) (Pi absurdMetadata (Var absurdMetadata 0) (Var absurdMetadata 1))
        case runResult (infer emptyEnv idTy) of
          Right ty -> ty @?= VUniverse absurdMetadata 1
          Left _ -> assertFailure "Expected successful inference",
      testCase "check dependent pair" $ do
        let sigmaTy = Sigma absurdMetadata (Universe absurdMetadata 0) (Var absurdMetadata 0)
            pairTm = Pair absurdMetadata (Universe absurdMetadata 0) (Universe absurdMetadata 0)
        case runResult (do ty <- eval emptyEnv sigmaTy; check emptyEnv pairTm ty) of
          Right () -> pure ()
          Left _ -> assertFailure "Expected successful checking",
      testCase "normalize fst pair" $ do
        let tm = Fst absurdMetadata (Pair absurdMetadata (Universe absurdMetadata 0) (Universe absurdMetadata 1))
        runResult (normalize emptyEnv tm) @?= Right (Universe absurdMetadata 0)
    ]
