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
module Main

import Serene.Reader
import Serene.Core
import System

%default covering

mutual
  syntaxEq : Syntax -> Syntax -> Bool
  syntaxEq (Atom _ a) (Atom _ b) = a == b
  syntaxEq (List _ as) (List _ bs) = allEq as bs
  syntaxEq (Seq _ as) (Seq _ bs) = allEq as bs
  syntaxEq (Quote _ a) (Quote _ b) = syntaxEq a b
  syntaxEq (QuasiQuote _ a) (QuasiQuote _ b) = syntaxEq a b
  syntaxEq (Unquote _ a) (Unquote _ b) = syntaxEq a b
  syntaxEq (UnquoteSplice _ a) (UnquoteSplice _ b) = syntaxEq a b
  syntaxEq (Str _ a) (Str _ b) = a == b
  syntaxEq _ _ = False

  allEq : List Syntax -> List Syntax -> Bool
  allEq [] [] = True
  allEq (x :: xs) (y :: ys) = syntaxEq x y && allEq xs ys
  allEq _ _ = False

expectOk : String -> String -> List Syntax -> IO Bool
expectOk name input expected =
  case parse input of
    Ok got =>
      if allEq got expected
        then do
          putStrLn $ "[PASS] " ++ name
          pure True
        else do
          putStrLn $ "[FAIL] " ++ name ++ " (unexpected AST)"
          pure False
    Err _ => do
      putStrLn $ "[FAIL] " ++ name ++ " (unexpected parse error)"
      pure False

expectErr : String -> String -> IO Bool
expectErr name input =
  case parse input of
    Ok _ => do
      putStrLn $ "[FAIL] " ++ name ++ " (expected parse error)"
      pure False
    Err _ => do
      putStrLn $ "[PASS] " ++ name
      pure True

countPassed : List Bool -> Nat
countPassed [] = 0
countPassed (True :: xs) = 1 + countPassed xs
countPassed (False :: xs) = countPassed xs

allPassed : List Bool -> Bool
allPassed [] = True
allPassed (True :: xs) = allPassed xs
allPassed (False :: _) = False

runTests : IO (List Bool)
runTests = do
  t1 <- expectOk "atom" "foo" [Atom (At 1 0) "foo"]
  t2 <- expectOk "list" "(+ 1 2)" [List (At 1 0) [Atom (At 1 1) "+", Atom (At 1 3) "1", Atom (At 1 5) "2"]]
  t3 <- expectOk "seq" "[+ 1 2]" [Seq (At 1 0) [Atom (At 1 1) "+", Atom (At 1 3) "1", Atom (At 1 5) "2"]]
  t4 <- expectOk "quote" "'x" [Quote (At 1 0) (Atom (At 1 1) "x")]
  t5 <- expectOk "quasiquote" "`x" [QuasiQuote (At 1 0) (Atom (At 1 1) "x")]
  t6 <- expectOk "unquote" ",x" [Unquote (At 1 0) (Atom (At 1 1) "x")]
  t7 <- expectOk "unquote splice" ",@xs" [UnquoteSplice (At 1 0) (Atom (At 1 2) "xs")]
  t8 <- expectOk "string escapes" "\"a\\nb\\t\\\"c\"" [Str (At 1 0) "a\nb\t\"c"]
  t9 <- expectOk "comments and whitespace" " ; c1\nfoo ; c2\n  bar" [Atom (At 2 0) "foo", Atom (At 3 2) "bar"]
  t10 <- expectOk "multiple top-level forms" "foo [bar] 'baz" [Atom (At 1 0) "foo", Seq (At 1 4) [Atom (At 1 5) "bar"], Quote (At 1 10) (Atom (At 1 11) "baz")]
  t11 <- expectErr "unterminated string" "\"abc"
  t12 <- expectErr "invalid escape" "\"\\x\""
  t13 <- expectErr "missing close list" "(a b"
  pure [t1, t2, t3, t4, t5, t6, t7, t8, t9, t10, t11, t12, t13]

main : IO ()
main = do
  results <- runTests
  let passed = countPassed results
  putStrLn $ "Passed " ++ show passed ++ "/" ++ show (length results) ++ " Reader tests"
  if allPassed results
     then pure ()
     else do
       putStrLn "Reader test suite failed"
       exitFailure
