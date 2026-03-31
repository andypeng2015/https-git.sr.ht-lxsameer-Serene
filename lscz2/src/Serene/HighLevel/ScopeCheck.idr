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
module Serene.HighLevel.ScopeCheck

import Data.List

import Serene.Core.Metadata
import Serene.Core.Errors
import Serene.Core.Result
import Serene.Reader
import Serene.HighLevel.Expr
import Serene.HighLevel.Env

%default total

-------------------------------------------------------------------------------
-- ScopeCtx
-------------------------------------------------------------------------------

||| Lexical scope context threaded through the scope checker.
|||
||| `locals` looks similar to `Env.bindings` but has different lifetime semantics:
||| `Env.bindings` is monotone (top-level names only accumulate), while `locals`
||| is stack-scoped — entries are added when entering a binder and discarded when
||| leaving. `withCounter` exists precisely to let the counter escape a
||| sub-traversal without leaking its locals into the outer scope.
|||
||| `counter` is a global monotone fresh-name counter, it only ever increases.
||| `locals` is the current lexical scope: source text name → uniquified `Name`.
record ScopeCtx where
  constructor MkScopeCtx
  counter : Nat
  locals  : List (String, Name)

initCtx : ScopeCtx
initCtx = MkScopeCtx 0 []

||| Allocate a fresh unique index for source text `s`, extend the local scope,
||| and return the updated context and the uniquified name.
bindName : String -> ScopeCtx -> (ScopeCtx, Name)
bindName s ctx =
  let n = MkName s (Just ctx.counter)
  in ({ counter $= S, locals $= ((s, n) ::) } ctx, n)

||| Replace the counter without touching locals.
||| Used to propagate the counter out of a binding scope.
withCounter : Nat -> ScopeCtx -> ScopeCtx
withCounter c ctx = { counter := c } ctx

-------------------------------------------------------------------------------
-- Atom resolution
-------------------------------------------------------------------------------

||| Resolve a bare `Atom` name to its semantic identity:
|||
|||   1. Local variable (most-recently-bound wins) → `Atom` with unique index
|||   2. Type constructor  (`BType`)    → `TyCon`
|||   3. Data constructor  (`BDataCon`) → `DataCon`
|||   4. Top-level def     (`BDef`)     → `Atom` (no unique index)
|||   5. Native macro      (`BMacro`)   → `Atom` (resolved at macro-expansion time)
|||   6. Unbound                        → `UnboundVariable` error
resolveAtom : Metadata -> Name -> Env -> ScopeCtx -> Result Expr
resolveAtom m n env ctx =
  case lookup n.text ctx.locals of
    Just uname => ok (Atom m uname)
    Nothing    => case lookupBinding n env of
      Just (BType    td)  => ok (TyCon   m td.tyName)
      Just (BDataCon _)   => ok (DataCon m n)
      Just (BDef     _ _) => ok (Atom    m n)
      Just (BMacro   _ _) => ok (Atom    m n)
      Nothing             => failure m UnboundVariable
                               "unbound variable: \{show n}"

-------------------------------------------------------------------------------
-- Scope Checking
-------------------------------------------------------------------------------

mutual
  ||| Scope-check a pattern.  Extends the context with fresh unique names for
  ||| every variable binding introduced by the pattern.  The updated context
  ||| (with new bindings) is returned together with the renamed pattern.
  scopePattern : ScopeCtx -> Pattern -> Result (ScopeCtx, Pattern)
  scopePattern ctx PWild     = ok (ctx, PWild)
  scopePattern ctx (PLit l)  = ok (ctx, PLit l)
  scopePattern ctx (PVar n)  =
    let (ctx', n') = bindName n.text ctx
    in ok (ctx', PVar n')
  scopePattern ctx (PComputed e) = do
    -- Computed patterns don't bind variables; scope-check the expression
    -- using the current locals but don't extend scope.
    -- We need the env here — but scopePattern doesn't take Env.
    -- For now, PComputed expressions are scope-checked at the call site
    -- (elaboration). Pass through unchanged.
    ok (ctx, PComputed e)
  scopePattern ctx (PCon n ps) = do
    (ctx', ps') <- scopePatterns ctx ps
    ok (ctx', PCon n ps')

  scopePatterns : ScopeCtx -> List Pattern -> Result (ScopeCtx, List Pattern)
  scopePatterns ctx []        = ok (ctx, [])
  scopePatterns ctx (p :: ps) = do
    (ctx', p')  <- scopePattern ctx p
    (ctx'', ps') <- scopePatterns ctx' ps
    ok (ctx'', p' :: ps')

  ||| Scope-check an expression.
  |||
  ||| Returns `(updated counter, scope-checked expression)`.
  ||| The `locals` of the incoming context are local to the call site; only
  ||| the counter ever propagates outward.
  scopeExpr : Env -> ScopeCtx -> Expr -> Result (Nat, Expr)

  -- Atom: resolve to TyCon / DataCon / local Atom / top-level Atom
  scopeExpr env ctx (Atom m n) = do
    e <- resolveAtom m n env ctx
    ok (ctx.counter, e)

  -- Already-resolved constructors: pass through unchanged (idempotent)
  scopeExpr _   ctx (TyCon   m n) = ok (ctx.counter, TyCon m n)
  scopeExpr _   ctx (DataCon m n) = ok (ctx.counter, DataCon m n)

  -- Leaves: no subterms to check
  scopeExpr _   ctx (Lit     m l)   = ok (ctx.counter, Lit m l)
  scopeExpr _   ctx (Universe m lv) = ok (ctx.counter, Universe m lv)
  scopeExpr _   ctx (Refl    m)     = ok (ctx.counter, Refl m)
  scopeExpr _   ctx (Hole    m nm)  = ok (ctx.counter, Hole m nm)

  -- Pi: scope domain type, bind name, scope codomain
  scopeExpr env ctx (Pi m (MkBinder bm q n ty) cod) = do
    (c1, ty')    <- scopeExpr env ctx ty
    let (ctx', n') = bindName n.text (withCounter c1 ctx)
    (c2, cod')   <- scopeExpr env ctx' cod
    ok (c2, Pi m (MkBinder bm q n' ty') cod')

  -- Lam: same structure as Pi
  scopeExpr env ctx (Lam m (MkBinder bm q n ty) body) = do
    (c1, ty')    <- scopeExpr env ctx ty
    let (ctx', n') = bindName n.text (withCounter c1 ctx)
    (c2, body')  <- scopeExpr env ctx' body
    ok (c2, Lam m (MkBinder bm q n' ty') body')

  -- Sigma: same structure as Pi
  scopeExpr env ctx (Sigma m (MkBinder bm q n ty) domCdr) = do
    (c1, ty')      <- scopeExpr env ctx ty
    let (ctx', n')  = bindName n.text (withCounter c1 ctx)
    (c2, domCdr')  <- scopeExpr env ctx' domCdr
    ok (c2, Sigma m (MkBinder bm q n' ty') domCdr')

  -- App: fn then arg, counter threads left-to-right
  scopeExpr env ctx (App m fn arg) = do
    (c1, fn')  <- scopeExpr env ctx fn
    (c2, arg') <- scopeExpr env (withCounter c1 ctx) arg
    ok (c2, App m fn' arg')

  -- Cons, Car, Cdr
  scopeExpr env ctx (Cons m a b) = do
    (c1, a') <- scopeExpr env ctx a
    (c2, b') <- scopeExpr env (withCounter c1 ctx) b
    ok (c2, Cons m a' b')

  scopeExpr env ctx (Car m e) = do
    (c, e') <- scopeExpr env ctx e
    ok (c, Car m e')

  scopeExpr env ctx (Cdr m e) = do
    (c, e') <- scopeExpr env ctx e
    ok (c, Cdr m e')

  -- Let: scope type, scope rhs (name not yet in scope), bind, scope body
  scopeExpr env ctx (Let m (MkBinder bm q n ty) rhs body) = do
    (c1, ty')   <- scopeExpr env ctx ty
    (c2, rhs')  <- scopeExpr env (withCounter c1 ctx) rhs
    let (ctx', n') = bindName n.text (withCounter c2 ctx)
    (c3, body') <- scopeExpr env ctx' body
    ok (c3, Let m (MkBinder bm q n' ty') rhs' body')

  -- Ann
  scopeExpr env ctx (Ann m q e ty) = do
    (c1, e')  <- scopeExpr env ctx e
    (c2, ty') <- scopeExpr env (withCounter c1 ctx) ty
    ok (c2, Ann m q e' ty')

  -- Case: scope scrutinee, then alternatives (each arm has its own binding scope)
  scopeExpr env ctx (Case m scrut alts) = do
    (c1, scrut') <- scopeExpr env ctx scrut
    (c2, alts')  <- scopeAlts env (withCounter c1 ctx) alts
    ok (c2, Case m scrut' alts')

  -- EqTy
  scopeExpr env ctx (EqTy m ty lhs rhs) = do
    (c1, ty')  <- scopeExpr env ctx ty
    (c2, lhs') <- scopeExpr env (withCounter c1 ctx) lhs
    (c3, rhs') <- scopeExpr env (withCounter c2 ctx) rhs
    ok (c3, EqTy m ty' lhs' rhs')

  -- Subst
  scopeExpr env ctx (Subst m mot prf v) = do
    (c1, mot') <- scopeExpr env ctx mot
    (c2, prf') <- scopeExpr env (withCounter c1 ctx) prf
    (c3, v')   <- scopeExpr env (withCounter c2 ctx) v
    ok (c3, Subst m mot' prf' v')

  -- Lazy / Force
  scopeExpr env ctx (ELazy m e) = do
    (c, e') <- scopeExpr env ctx e
    ok (c, ELazy m e')

  scopeExpr env ctx (EForce m e) = do
    (c, e') <- scopeExpr env ctx e
    ok (c, EForce m e')

  -- Inductive: scope-check each constructor type in the current env.
  -- `Self` in constructor types resolves via the env (see scopeDecl for DDefType).
  scopeExpr env ctx (Inductive m ctors) = do
    (c, ctors') <- scopeCtors env ctx ctors
    ok (c, Inductive m ctors')

  -- LamCase: each arm has an independent binding scope
  scopeExpr env ctx (LamCase m arms) = do
    (c, arms') <- scopeArms env ctx arms
    ok (c, LamCase m arms')

  -- Helpers for Case alternatives
  scopeAlts : Env -> ScopeCtx -> List CaseAlt -> Result (Nat, List CaseAlt)
  scopeAlts _   ctx []        = ok (ctx.counter, [])
  scopeAlts env ctx (a :: as) = do
    (c1, a')  <- scopeAlt env ctx a
    (c2, as') <- scopeAlts env (withCounter c1 ctx) as
    ok (c2, a' :: as')

  scopeAlt : Env -> ScopeCtx -> CaseAlt -> Result (Nat, CaseAlt)
  scopeAlt env ctx (MkCaseAlt m pat body) = do
    (ctx', pat') <- scopePattern ctx pat
    (c, body')   <- scopeExpr env ctx' body
    ok (c, MkCaseAlt m pat' body')

  -- Helpers for LamCase arms
  scopeArms : Env -> ScopeCtx -> List (Pattern, Expr) -> Result (Nat, List (Pattern, Expr))
  scopeArms _   ctx []               = ok (ctx.counter, [])
  scopeArms env ctx ((p, e) :: rest) = do
    (ctx', p')  <- scopePattern ctx p
    (c1, e')    <- scopeExpr env ctx' e
    (c2, rest') <- scopeArms env (withCounter c1 ctx) rest
    ok (c2, (p', e') :: rest')

  -- Scope-check a list of constructor declarations.
  -- Constructor types are scoped in the current env (no new locals).
  scopeCtors : Env -> ScopeCtx -> List (Name, Expr) -> Result (Nat, List (Name, Expr))
  scopeCtors _   ctx []                = ok (ctx.counter, [])
  scopeCtors env ctx ((n, ty) :: rest) = do
    (c1, ty')   <- scopeExpr env ctx ty
    (c2, rest') <- scopeCtors env (withCounter c1 ctx) rest
    ok (c2, (n, ty') :: rest')

-------------------------------------------------------------------------------
-- Top-level declarations
-------------------------------------------------------------------------------

-- Scope-check a single top-level declaration, returning the extended Env,
-- the new counter value, and the checked Decl.
-- `covering` because calling extend / extendType constructs Binding values,
-- and Binding is in the same mutual group as Env (negative via BMacro).
covering
scopeDecl : Env -> ScopeCtx -> Decl -> Result (Env, Nat, Decl)

scopeDecl env ctx (DDef m (MkBinder bm q n ty) body) = do
  (c1, ty')   <- scopeExpr env ctx ty
  (c2, body') <- scopeExpr env (withCounter c1 ctx) body
  let env' = extend n (BDef ty' body') env
  ok (env', c2, DDef m (MkBinder bm q n ty') body')

scopeDecl env ctx (DDefType m (MkTypeDecl tyName kind ctors)) = do
  (c1, kind') <- scopeExpr env ctx kind
  -- Register the type name and `Self` so that constructor types can refer to
  -- the enclosing type by name or via the `Self` keyword.
  -- `Self` resolves to `TyCon tyName` via the BType lookup in resolveAtom.
  let stub        = MkTypeDecl tyName kind' []
      envWithSelf = extend (mkName "Self") (BType stub)
                      (extendType stub env)
  (c2, ctors') <- scopeCtors envWithSelf (withCounter c1 ctx) ctors
  let td'  = MkTypeDecl tyName kind' ctors'
  -- Build the final env from the original (not from envWithSelf), so the
  -- stub is replaced by the full TypeDecl.
  let env' = extendType td' env
  ok (env', c2, DDefType m td')

-- Scope-check a full program left-to-right.
-- The env grows as each declaration is processed.
covering
scopeProgram : Env -> ScopeCtx -> List Decl -> Result (Env, List Decl)
scopeProgram env _   []        = ok (env, [])
scopeProgram env ctx (d :: ds) = do
  (env', c, d') <- scopeDecl env ctx d
  (env'', ds')  <- scopeProgram env' (withCounter c ctx) ds
  ok (env'', d' :: ds')

-------------------------------------------------------------------------------
-- Public API
-------------------------------------------------------------------------------

||| Scope-check a list of top-level declarations starting from `initEnv`.
|||
||| Top-level forms are processed strictly left-to-right; a name is in scope
||| only for declarations that follow its definition.
|||
||| On success returns the final `Env` (augmented with all new defs and types)
||| and the scope-checked declarations (with unique binder indices assigned and
||| all `Atom` nodes resolved to `TyCon`, `DataCon`, or named variables).
public export covering
scopeCheckProgram : Env -> List Decl -> Result (Env, List Decl)
scopeCheckProgram initEnv decls = scopeProgram initEnv initCtx decls
