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

import Data.Int (Int64)
import Data.Text qualified as T
import Serene.Core
import Serene.CoreTT.Expression
import Serene.Pipeline (Pass, PassT (Pass))
import Prelude hiding (print)


{- | Lower typechecked CoreTT programs into a tiny LLVM IR module.

This is a stage-0 bridge from CoreTT to LLVM text. It supports normalized
universes and primitive literals (i64/f64/Str). Unsupported terms fail with a
clear `NotImplemented` error so future work can extend lowering construct by
construct.
-}
compilePreparedPrograms :: [ElaboratedProgram] -> Result Text
compilePreparedPrograms programs = do
  lowered <- mapM compileOne (zip [0 :: Int ..] programs)
  let globals = concatMap loweredGlobals lowered
      functions = concatMap loweredFunction lowered
  ok $ T.unlines $ moduleHeader <> globals <> functions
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


data LoweredExpr = LoweredExpr
  { loweredGlobals :: [Text],
    loweredFunction :: [Text]
  }


data LoweredTerm
  = LI64 Int64
  | LF64 Double
  | LStr Text Text Int


compileOne :: (Int, ElaboratedProgram) -> Result LoweredExpr
compileOne (idx, program) = do
  lowered <- lowerTerm idx (normalizedCoreTerm program)
  let fnName = "@serene_expr_" <> show idx
      rawDoc = "; raw: " <> print (rawCoreTerm program)
      normDoc = "; normalized: " <> print (normalizedCoreTerm program)
      tyDoc = "; inferred-type: " <> print (inferredType program)
      body = case lowered of
        LI64 n -> ["define fastcc i64 " <> fnName <> "() {", "entry:", "  ret i64 " <> show n, "}", ""]
        LF64 n -> ["define fastcc double " <> fnName <> "() {", "entry:", "  ret double " <> show n, "}", ""]
        LStr symbol _ strLen ->
          [ "define fastcc i8* " <> fnName <> "() {",
            "entry:",
            "  ret i8* getelementptr inbounds ([" <> show strLen <> " x i8], [" <> show strLen <> " x i8]* " <> symbol <> ", i64 0, i64 0)",
            "}",
            ""
          ]
      globals = case lowered of
        LStr symbol bytes strLen ->
          [symbol <> " = private unnamed_addr constant [" <> show strLen <> " x i8] c\"" <> bytes <> "\"", ""]
        _ -> []
  ok $ LoweredExpr globals (rawDoc : normDoc : tyDoc : body)


lowerTerm :: Int -> Term -> Result LoweredTerm
lowerTerm idx = \case
  Universe _ n -> ok $ LI64 (fromIntegral n)
  LitI64 _ n -> ok $ LI64 n
  LitF64 _ n -> ok $ LF64 n
  LitString _ s ->
    let encoded = encodeCString (toText s)
        strLen = T.length encoded `div` 3
     in ok $ LStr ("@serene_str_" <> show idx) encoded strLen
  Ann _ tm _ -> lowerTerm idx tm
  tm ->
    failure
      (metadata tm)
      NotImplemented
      ("CoreTT -> LLVM lowering is currently implemented only for normalized universes and primitive literals. Got: " <> print tm)


encodeCString :: Text -> Text
encodeCString txt = T.concatMap enc txt <> "\\00"
  where
    enc '"' = "\\22"
    enc '\\' = "\\5C"
    enc c
      | fromEnum c >= 32 && fromEnum c <= 126 = "\\" <> hex2 (fromEnum c)
      | otherwise = "\\3F"


hex2 :: Int -> Text
hex2 n =
  let digits = "0123456789ABCDEF" :: Text
      hi = T.singleton (T.index digits (n `div` 16))
      lo = T.singleton (T.index digits (n `mod` 16))
   in hi <> lo
