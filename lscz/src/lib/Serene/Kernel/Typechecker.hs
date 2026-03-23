module Serene.Kernel.Typechecker where

import Serene.Core
import Serene.Kernel.TT


-----------------------------------------------------------------------------
-- Bidirectional type checker
-----------------------------------------------------------------------------
infer :: Env -> Term -> Result Value
infer env = \case
  -- infer the type of value that Var is pointing to
  Var ix -> case lookup env ix of
    Nothing ->
      failure
        absurdMetadata
        OutOfRangeIndex
        "unbound variable — this is a compiler bug"
    Just (_, ty) -> ok ty
  U i -> ok $ VU (i + 1)
  -- An annotation (t : T): evaluate T to a value, check t against it,
  -- return the evaluated type. This is the key mode-switch from check to infer.
  Ann t ty -> do
    -- First check that ty is itself a type by inferring its type
    -- and verifying it is a universe.
    type_of_ty <- infer env ty
    case type_of_ty of
      VU _ -> do
        vty <- eval env ty
        check env t vty
        ok vty
      _otherwise ->
        -- TODO: include the type_of_ty in the err message
        failure absurdMetadata NotAType "Not a type"
  -- To infer the type of (f arg):
  -- 1. Infer the type of f — must be a VPi
  -- 2. Check arg against the domain
  -- 3. Open the codomain closure with the evaluated arg
  App f arg -> do
    type_of_f <- infer env f
    case type_of_f of
      VPi _ dom codom -> do
        check env arg dom
        varg <- eval env arg
        applyClosure codom varg
      _otherwise ->
        failure
          absurdMetadata
          Can'tCall
          "applied a non-function"
  -- To infer the type of Π(x : A). B:
  -- 1. Infer the type of A — must be a universe
  -- 2. Evaluate A to a value
  -- 3. Check B in an extended context, also must be a universe
  -- 4. The whole Pi lives at the max of the two universe levels
  Pi n a b -> do
    type_of_a <- infer env a
    case type_of_a of
      VU i -> do
        va <- eval env a
        -- Do we need to: extendBinders (extendBinders env n va) n $ VNeutral (NVar (contextDepth env))
        let env' = extendBinders env n va
        type_of_b <- infer env' b
        case type_of_b of
          VU j -> ok (VU (max i j))
          _otherwise ->
            failure
              absurdMetadata
              NotAType
              "codomain of Pi does not inhabit a universe"
      _otherwise ->
        failure
          absurdMetadata
          NotAType
          "domain of Pi does not inhabit a universe"

  -- Lambdas cannot be inferred without an annotation — they must be checked.
  Lambda _ _ ->
    -- Since we don't know the type of the parameter we would need
    -- an annotation. I made a mistake by assuming that like the high level
    -- language the parameter can be an expression too. In core lang we intentionally
    -- don't do that.
    failure
      absurdMetadata
      InferenceFailure
      "cannot infer the type of a lambda, add an annotation"
  Let {} ->
    failure
      absurdMetadata
      TODO
      "TODO"


-- Check a term against an expected type.
check :: Env -> Term -> Value -> Result ()
check env term expected = case (term, expected) of
  -- To check λx.t against Π(x:A).B:
  -- Extend env with a fresh variable of type A,
  -- then check the body t against the opened codomain B.
  (Lambda n body, VPi _ dom codom) -> do
    let freshVar = VNeutral (NVar (contextDepth env))
        -- Do we need to: extendBinders (extendBinders env n dom) freshVar
        env' = extendBinders env n dom
    type_of_codom <- applyClosure codom freshVar
    check env' body type_of_codom
  -- In all other cases, infer the type and compare with defEq.
  _otherwise -> do
    inferred <- infer env term
    let depth = contextDepth env
    eq <- defEq depth inferred expected
    if eq
      then ok ()
      -- TODO: Report both types in the err message
      else
        failure
          absurdMetadata
          TypeMismatch
          $ "inferred type does not match expected type, Expected: "
            <> show expected
            <> " got: "
            <> show inferred
