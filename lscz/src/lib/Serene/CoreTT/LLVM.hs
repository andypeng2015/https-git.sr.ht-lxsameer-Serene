{-# LANGUAGE StrictData #-}

{- |
Module      :  Serene
Copyright   :  (c) Sameer Rahmani 2019-2026,
License     :  GPL-3.0-or-later (see the file LICENSE)

Maintainer  :  lxsameer@gnu.org
Stability   :  alpha
Portability :  portable
-}
module Serene.CoreTT.LLVM (
  compilePreparedPrograms,
  codegenPass,
) where

import Data.Text qualified as T
import Serene.Core
import Serene.CoreTT.Expression
import Serene.Pipeline (Pass, PassT (Pass))
import Prelude hiding (print)


{- | Lower typechecked CoreTT programs into a tiny LLVM IR module.

This is a stage-0 bridge from CoreTT to LLVM text. It intentionally supports
only closed terms that normalize to universes. Unsupported terms fail with a
clear `NotImplemented` error so future work can extend lowering construct by
construct.
-}
compilePreparedPrograms :: [ElaboratedProgram] -> Result Text
compilePreparedPrograms programs = do
  functions <- mapM compileOne (zip [0 :: Int ..] programs)
  ok $ T.unlines $ moduleHeader <> concat functions
  where
    moduleHeader =
      [ "; ModuleID = 'serene.corett'",
        "source_filename = \"serene.corett\"",
        ""
      ]


codegenPass :: Pass (a, [ElaboratedProgram]) (a, Text)
codegenPass = Pass $ \(state, programs) -> do
  llvm <- compilePreparedPrograms programs
  ok (state, llvm)


compileOne :: (Int, ElaboratedProgram) -> Result [Text]
compileOne (idx, program) = do
  body <- lowerTerm (normalizedCoreTerm program)
  let fnName = "@serene_expr_" <> show idx
      rawDoc = "; raw: " <> print (rawCoreTerm program)
      normDoc = "; normalized: " <> print (normalizedCoreTerm program)
      tyDoc = "; inferred-type: " <> print (inferredType program)
  ok
    [ rawDoc,
      normDoc,
      tyDoc,
      "define fastcc i64 " <> fnName <> "() {",
      "entry:",
      "  ret i64 " <> show body,
      "}",
      ""
    ]


lowerTerm :: Term -> Result Int
lowerTerm = \case
  Universe _ n -> ok n
  Ann _ tm _ -> lowerTerm tm
  tm ->
    failure
      (metadata tm)
      NotImplemented
      ("CoreTT -> LLVM lowering is currently implemented only for normalized universes. Got: " <> print tm)
