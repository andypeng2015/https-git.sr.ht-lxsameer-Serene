module Serene.CoreTTTests where

import Serene.Compiler (highAnalyzePass, llvmPipelineCoreTT, llvmPipelineExprCoreTT, preparePipelineCoreTT)
import Serene.CoreTT.Expression
import Serene.CoreTT.LLVM (compilePreparedPrograms)
import Serene.Expression qualified as High
import Serene.Metadata
import Serene.Pipeline (runPass, (|>))
import Serene.Reader qualified as Reader
import Serene.Result
import Serene.Semantics qualified as HighSem
import Test.Tasty
import Test.Tasty.HUnit
import Prelude hiding (print)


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
        runResult (normalize emptyEnv tm) @?= Right (Universe absurdMetadata 0),
      testCase "elaborate nested lambda uses de Bruijn indices" $ do
        let high =
              High.ELambda
                absurdMetadata
                (High.EAtom absurdMetadata (High.Atom "x"))
                ( High.ELambda
                    absurdMetadata
                    (High.EAtom absurdMetadata (High.Atom "y"))
                    (High.EApp absurdMetadata (High.EAtom absurdMetadata (High.Atom "x")) [High.EAtom absurdMetadata (High.Atom "y")])
                )
            expected = Lam absurdMetadata (Lam absurdMetadata (App absurdMetadata (Var absurdMetadata 1) (Var absurdMetadata 0)))
        runResult (elaborate high) @?= Right expected,
      testCase "elaborate and prepare a universe annotation" $ do
        let high = High.EAnn absurdMetadata (High.Atom "Type") (High.EAtom absurdMetadata (High.Atom "Type1"))
            expected =
              ElaboratedProgram
                { rawCoreTerm = Ann absurdMetadata (Universe absurdMetadata 0) (Universe absurdMetadata 1),
                  inferredType = VUniverse absurdMetadata 1,
                  normalizedCoreTerm = Universe absurdMetadata 0
                }
        runResult (elaborateAndPrepare high) @?= Right expected,
      testCase "elaborate i64 literal" $ do
        let high = High.ELiteral absurdMetadata (High.LNum (High.NI 42))
            expected =
              ElaboratedProgram
                { rawCoreTerm = LitI64 absurdMetadata 42,
                  inferredType = VTyI64 absurdMetadata,
                  normalizedCoreTerm = LitI64 absurdMetadata 42
                }
        runResult (elaborateAndPrepare high) @?= Right expected,
      testCase "elaborate string literal" $ do
        let high = High.ELiteral absurdMetadata (High.LStr "hello")
            expected =
              ElaboratedProgram
                { rawCoreTerm = LitString absurdMetadata "hello",
                  inferredType = VTyString absurdMetadata,
                  normalizedCoreTerm = LitString absurdMetadata "hello"
                }
        runResult (elaborateAndPrepare high) @?= Right expected,
      testCase "elaborate program supports top-level def inlining" $ do
        let program =
              [ High.EDef
                  absurdMetadata
                  (High.EAtom absurdMetadata (High.Atom "id"))
                  ( High.ELambda
                      absurdMetadata
                      (High.EAtom absurdMetadata (High.Atom "x"))
                      (High.EAtom absurdMetadata (High.Atom "x"))
                  ),
                High.EApp
                  absurdMetadata
                  (High.EAtom absurdMetadata (High.Atom "id"))
                  [High.EAtom absurdMetadata (High.Atom "Type")]
              ]
            expectedCore = App absurdMetadata (Lam absurdMetadata (Var absurdMetadata 0)) (Universe absurdMetadata 0)
        case runResult (elaborateProgram program) of
          Right [prepared] -> rawCoreTerm prepared @?= expectedCore
          Right _ -> assertFailure "Expected a single elaborated expression"
          Left _ -> assertFailure "Expected successful elaboration",
      testCase "high-level annotation form is produced by semantics" $ do
        let stx = [Reader.List absurdMetadata [Reader.Atom absurdMetadata ":", Reader.Atom absurdMetadata "x", Reader.Atom absurdMetadata "Type"]]
        runResult (runPass HighSem.analyzePass stx)
          @?= Right [High.EAnn absurdMetadata (High.Atom "x") (High.EAtom absurdMetadata (High.Atom "Type"))],
      testCase "compile prepared program to LLVM IR" $ do
        let prepared =
              ElaboratedProgram
                { rawCoreTerm = Universe absurdMetadata 0,
                  inferredType = VUniverse absurdMetadata 1,
                  normalizedCoreTerm = Universe absurdMetadata 0
                }
            expected =
              unlines
                [ "; ModuleID = 'serene.corett'",
                  "source_filename = \"serene.corett\"",
                  "",
                  "; raw: (U 0)",
                  "; normalized: (U 0)",
                  "; inferred-type: (U 1)",
                  "define fastcc i64 @serene_expr_0() {",
                  "entry:",
                  "  ret i64 0",
                  "}",
                  ""
                ]
        runResult (compilePreparedPrograms [prepared]) @?= Right expected,
      testCase "compile f64 literal to LLVM IR" $ do
        let prepared =
              ElaboratedProgram
                { rawCoreTerm = LitF64 absurdMetadata 3.5,
                  inferredType = VTyF64 absurdMetadata,
                  normalizedCoreTerm = LitF64 absurdMetadata 3.5
                }
            expected =
              unlines
                [ "; ModuleID = 'serene.corett'",
                  "source_filename = \"serene.corett\"",
                  "",
                  "; raw: 3.5",
                  "; normalized: 3.5",
                  "; inferred-type: f64",
                  "define fastcc double @serene_expr_0() {",
                  "entry:",
                  "  ret double 3.5",
                  "}",
                  ""
                ]
        runResult (compilePreparedPrograms [prepared]) @?= Right expected,
      testCase "compile string literal to LLVM IR" $ do
        let prepared =
              ElaboratedProgram
                { rawCoreTerm = LitString absurdMetadata "a",
                  inferredType = VTyString absurdMetadata,
                  normalizedCoreTerm = LitString absurdMetadata "a"
                }
            expected =
              unlines
                [ "; ModuleID = 'serene.corett'",
                  "source_filename = \"serene.corett\"",
                  "",
                  "@serene_str_0 = private unnamed_addr constant [2 x i8] c\"\\61\\00\"",
                  "",
                  "; raw: \"a\"",
                  "; normalized: \"a\"",
                  "; inferred-type: Str",
                  "define fastcc i8* @serene_expr_0() {",
                  "entry:",
                  "  ret i8* getelementptr inbounds ([2 x i8], [2 x i8]* @serene_str_0, i64 0, i64 0)",
                  "}",
                  ""
                ]
        runResult (compilePreparedPrograms [prepared]) @?= Right expected,
      testCase "llvm pipeline emits module for prepared expression" $ do
        let input = "(: Type Type1)"
        case runResult (runPass llvmPipelineCoreTT (emptyEnv, input)) of
          Right (_, output) ->
            output
              @?= unlines
                [ "; ModuleID = 'serene.corett'",
                  "source_filename = \"serene.corett\"",
                  "",
                  "; raw: (ann (U 0) (U 1))",
                  "; normalized: (U 0)",
                  "; inferred-type: (U 1)",
                  "define fastcc i64 @serene_expr_0() {",
                  "entry:",
                  "  ret i64 0",
                  "}",
                  ""
                ]
          Left _ -> assertFailure "Expected llvm pipeline to succeed",
      testCase "llvm expr pipeline emits module from analyzed expression" $ do
        let exprs = [High.ELiteral absurdMetadata (High.LNum (High.NI 9))]
        case runResult (runPass llvmPipelineExprCoreTT (emptyEnv, exprs)) of
          Right (_, output) ->
            output
              @?= unlines
                [ "; ModuleID = 'serene.corett'",
                  "source_filename = \"serene.corett\"",
                  "",
                  "; raw: 9",
                  "; normalized: 9",
                  "; inferred-type: i64",
                  "define fastcc i64 @serene_expr_0() {",
                  "entry:",
                  "  ret i64 9",
                  "}",
                  ""
                ]
          Left _ -> assertFailure "Expected llvm expr pipeline to succeed",
      testCase "highAnalyzePass + llvm expr pipeline works end-to-end from syntax" $ do
        let stx = [Reader.Atom absurdMetadata "1.5"]
        case runResult (runPass (highAnalyzePass |> llvmPipelineExprCoreTT) (emptyEnv, stx)) of
          Right (_, output) ->
            output
              @?= unlines
                [ "; ModuleID = 'serene.corett'",
                  "source_filename = \"serene.corett\"",
                  "",
                  "; raw: 1.5",
                  "; normalized: 1.5",
                  "; inferred-type: f64",
                  "define fastcc double @serene_expr_0() {",
                  "entry:",
                  "  ret double 1.5",
                  "}",
                  ""
                ]
          Left _ -> assertFailure "Expected highAnalyzePass + llvm expr pipeline to succeed",
      testCase "prepare pipeline parses/analyzes/elaborates program" $ do
        let input = "(def id (λ x x)) (id Type)"
        case runResult (runPass preparePipelineCoreTT (emptyEnv, input)) of
          Right (_, [prepared]) -> print (rawCoreTerm prepared) @?= "((lam (var 0)) (U 0))"
          Right _ -> assertFailure "Expected exactly one prepared expression"
          Left _ -> assertFailure "Expected pipeline to succeed"
    ]
