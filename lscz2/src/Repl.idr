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
import Data.Maybe
import Serene.Core.Errors
import Serene.Core.Result
import Serene.Pipeline
import Serene.HighLevel.Env
import Serene.HighLevel.MacroExpand
import Serene.Compiler.Pipelines

-- Extract the value following `flag` in an argument list.
getFlag : String -> List String -> Maybe String
getFlag _    []               = Nothing
getFlag flag (x :: val :: xs) = if x == flag then Just val
                                              else getFlag flag (val :: xs)
getFlag flag (_ :: xs)        = getFlag flag xs


replLoop : String -> (String -> Env -> Pass String (Env, String)) -> Env -> IO ()
replLoop ns pipeline env = do
  putStr "serene> "
  eof <- fEOF stdin
  if eof
    then putStrLn "\nBye!"
    else do
      line <- getLine
      case line of
        ":quit" => putStrLn "Bye!"
        ":q"    => putStrLn "Bye!"
        ""      => replLoop ns pipeline env
        _       => case runResult ((pipeline ns env).runPass line) of
          Left errs         => putStrLn (showErrors errs) *> replLoop ns pipeline env
          Right (env', str) => putStrLn str *> replLoop ns pipeline env'


main : IO ()
main = do
  args <- getArgs
  let pname  = fromMaybe "check" (getFlag "--pipeline" args)
  let pnames = map fst availablePipelines
  case lookupPipeline pname of
    Nothing =>
      die "Unknown pipeline '\{pname}'. Available: \{show pnames}"
    Just pipeline => do
      putStrLn "Serene REPL (lscz2 stage0) [pipeline: \{pname}]"
      putStrLn "Type :q or :quit to exit"
      replLoop "repl" pipeline builtinEnv
