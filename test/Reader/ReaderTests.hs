{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-2.0-only (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  experimental
Portability :  portable
-}
module Main where

import Serene.Reader
import Test.Tasty
import Test.Tasty.HUnit
import Text.Megaparsec.Error


main :: IO ()
main = defaultMain tests


parse :: Text -> Either (ParseErrorBundle Text Void) [AST]
parse = parseText "serene.core.test"


tests :: TestTree
tests =
  testGroup
    "Tests"
    [ testCase "Read symbol namespaceless symbol" $
        case parse "x" of
          Right [Symbol _ Nothing name] -> name @=? "x"
          _ -> assertFailure "Should not happen"
    ]
