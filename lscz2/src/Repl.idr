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
module Repl

import System
import System.File
import Data.List1
import Serene.Core.Errors
import Serene.Core.Result
import Serene.Pipeline
import Serene.HighLevel.Env
import Serene.HighLevel.MacroExpand
import Serene.Compiler.Pipelines

replLoop : Env -> IO ()
replLoop env = do
  putStr "serene> "
  eof <- fEOF stdin
  if eof
    then putStrLn "\nBye!"
    else do
      line <- getLine
      case line of
        ":quit" => putStrLn "Bye!"
        ":q"    => putStrLn "Bye!"
        ""      => replLoop env
        _       => case runResult ((scopeCheked "repl" env).runPass line) of
          Left errs         => putStrLn (showErrors errs) *> replLoop env
          Right (env', str) => putStrLn str *> replLoop env'

main : IO ()
main = do
  putStrLn "Serene REPL (lscz2 stage0)"
  putStrLn "Type :q or :quit to exit"
  replLoop builtinEnv
