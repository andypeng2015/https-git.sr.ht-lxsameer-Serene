{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2025,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  experimental
Portability :  portable
-}
module Main where

import Data.List
import Data.Text (splitOn, strip)
import Serene.Reader
import System.Directory (listDirectory)
import System.Environment (getEnv)
import System.FilePath (joinPath)
import Test.Tasty
import Test.Tasty.HUnit
import Text.Megaparsec.Error


-- We don't care if this function throws any exception
-- Since it will just break the tests and that's fine
collectTests :: IO [(Text, Text, Text)]
collectTests = do
  testdir <- getEnv "SERENE_TEST_DIR"
  files <- listDirectory testdir
  mapM (testContent testdir) $ filter (isSuffixOf ".reader.srn") files
  where
    testContent :: FilePath -> FilePath -> IO (Text, Text, Text)
    testContent dir file = do
      content <- decodeUtf8Strict <$> readFileBS (joinPath [dir, file])
      case content of
        Right c -> do
          case splitOn "===\n" c of
            [name, form, expected] -> return (strip name, form, strip expected)
            _any -> error "Test format is wrong."
        Left e -> error . show $ e


toTest :: (Text, Text, Text) -> TestTree
toTest (name, given, expected) = testCase (toString name) $ do
  case parse given of
    Right e -> show e @=? expected
    Left e -> assertFailure $ show e


dataTests :: [TestTree] -> TestTree
dataTests = testGroup "Data Tests"


main :: IO ()
main = do
  testData <- collectTests
  defaultMain $ tests $ dataTests (map toTest testData)


parse :: Text -> Either (ParseErrorBundle Text Void) [AST]
parse = parseText "serene.core.test"


tests :: TestTree -> TestTree
tests datatests =
  testGroup
    "Tests"
    [symbols, str, num, keyword, quote, lists, datatests]


symbols :: TestTree
symbols =
  testGroup
    "Symbol"
    [ testCase "Read symbol" $
        case parse "x" of
          Right [Symbol _ Nothing name] -> name @=? "x"
          _ -> assertFailure "Should not happen",
      testCase
        "Read fully qualified symbol"
        $ case parse "somens/symbol " of
          Right [Symbol _ (Just x) name] -> (x, name) @=? ("somens", "symbol")
          _ -> assertFailure "Should not happen",
      testCase
        "Read symbol, respects terminators (#)"
        $ case parse "abc#xyz " of
          Right [Symbol _ Nothing name] -> name @=? "abc"
          Left e -> do
            printParserErrors "somens#symbol " e
            assertFailure "ParseError"
          _any -> assertFailure "should not happen",
      testCase
        "Read symbol, respects terminators (~)"
        $ case parse "abc~htnt" of
          Right [Symbol _ Nothing name] -> name @=? "abc"
          Right v -> (assertFailure . show) v
          Left e -> do
            printParserErrors "somens#symbol " e
            assertFailure "ParseError",
      testCase
        "Can't read symbols with multiple ns delimiters"
        $ case parse "somens/symbol/fail" of
          Right x -> assertFailure $ "Should not happen" <> show x
          _ -> assertBool "ParseError" True
    ]


str :: TestTree
str =
  testGroup
    "Strings"
    [ testCase "Read simple strings" $
        case parse "\"hello world\"" of
          Right [String _ s] -> s @=? "hello world"
          _ -> assertFailure "Should not happen",
      testCase
        "Read escaped strings"
        $ case parse "\"hello \\\"world\\\"\"" of
          Right [String _ s] -> s @=? "hello \"world\""
          _ -> assertFailure "Should not happen",
      testCase
        "Read escaped strings"
        $ case parse "\"hello \\\"world\\\"\" sym" of
          Right [String _ s, _] -> s @=? "hello \"world\""
          _ -> assertFailure "Should not happen"
    ]


num :: TestTree
num =
  testGroup
    "Numbers"
    [ testCase "Read unsigned integers" $
        case parse "42" of
          Right [Number _ (I' i)] -> i @=? 42
          Right e -> assertFailure $ "Unexpected: " <> show e
          _any -> assertFailure "Should not happen",
      testCase "Read unsigned float" $
        case parse "42.2" of
          Right [Number _ (F' d)] -> d @=? 42.2
          Right e -> assertFailure $ "Unexpected: " <> show e
          _any -> assertFailure "Should not happen",
      testCase -- TODO: Do we want this?
        "Read unsigned integer"
        $ case parse "42.0" of
          Right [Number _ (I' i)] -> i @=? 42
          Right e -> assertFailure $ "Unexpected: " <> show e
          _any -> assertFailure "Should not happen",
      testCase "Read signed integers" $
        case parse "-42" of
          Right [Number _ (I' i)] -> i @=? -42
          Right e -> assertFailure $ "Unexpected: " <> show e
          _any -> assertFailure "Should not happen",
      testCase "Read positive integers" $
        case parse "+42" of
          Right [Number _ (I' i)] -> i @=? 42
          Right e -> assertFailure $ "Unexpected: " <> show e
          _any -> assertFailure "Should not happen",
      testCase "Read number followed by other expressions without space" $
        case parse "42e" of
          Right [Number _ (I' i), Symbol _ Nothing name] -> do
            i @=? 42
            name @=? "e"
          Right e -> assertFailure $ "Unexpected: " <> show e
          _any -> assertFailure "Should not happen"
    ]


keyword :: TestTree
keyword =
  testGroup
    "Keywords"
    [ testCase "Read keywords" $
        case parse ":x" of
          Right [Keyword _ k] -> k @=? "x"
          Right e -> assertFailure $ "Unexpected: " <> show e
          _any -> assertFailure "Should not happen",
      testCase "Read fully qualified keywords as just keywords" $
        case parse ":x/y" of
          Right [Keyword _ k] -> k @=? "x/y"
          Right e -> assertFailure $ "Unexpected: " <> show e
          _any -> assertFailure "Should not happen",
      testCase
        "Read fully qualified keywords as just keywords (Multi part)"
        $ case parse ":x/y/hnt" of
          Right [Keyword _ k] -> k @=? "x/y/hnt"
          Right e -> assertFailure $ "Unexpected: " <> show e
          _any -> assertFailure "Should not happen",
      testCase
        "Read fully qualified keywords as just keywords (doubl :)"
        $ case parse "::x/y/hnt" of
          Right [Keyword _ k] -> k @=? ":x/y/hnt"
          Right e -> assertFailure $ "Unexpected: " <> show e
          _any -> assertFailure "Should not happen"
    ]


quote :: TestTree
quote =
  testGroup
    "Quote"
    [ testCase "Read quoted expressions" $
        case parse "'x" of
          Right [Quote _ (Symbol _ Nothing name)] -> name @=? "x"
          Right e -> assertFailure $ "Unexpected: " <> show e
          _any -> assertFailure "Should not happen",
      testCase "Read quoted keywords" $
        case parse "':x/y" of
          Right [Quote _ (Keyword _ k)] -> k @=? "x/y"
          Right e -> assertFailure $ "Unexpected: " <> show e
          _any -> assertFailure "Should not happen"
    ]


lists :: TestTree
lists =
  testGroup
    "Lists"
    [ testCase "Read lists of symbols" $
        case parse "(x 32) " of
          Right [List _ [Symbol _ Nothing x, (Number _ (I' i))]] -> do
            x @=? "x"
            i @=? 32
          _any -> assertFailure "Should not happen",
      testCase "Read empty lists" $
        case parse "() " of
          Right [List _ l] -> l @=? []
          _any -> assertFailure "Should not happen"
    ]


multiform :: TestTree
multiform =
  testGroup
    "Forms"
    []
