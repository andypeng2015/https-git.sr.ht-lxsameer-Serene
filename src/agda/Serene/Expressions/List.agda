-- DepType/STypeExamples.agda
-- Agda translation of Haskell `IsType` and Serene expression classes

{-# OPTIONS --without-K --exact-split #-}
module Serene.Expressions.List where

open import Agda.Primitive using (Level; _⊔_; lsuc; lzero)
open import Data.Unit using (⊤; tt)
open import Data.Empty
open import Data.Bool using (Bool; true; false)
open import Data.Nat using (ℕ; zero; suc)
open import Data.List using (List; []; _∷_)
open import Relation.Binary.PropositionalEquality using (_≡_; refl)
open import Data.Sum using (_⊎_; inj₁; inj₂)
open import Function using (_$_)

primId : ∀ {ℓ} {X : Set ℓ} → X → X
primId x = x

-- | The IsType record captures intro, elim, β and η laws
record IsType (A : Set) : Set₁ where
  field
    Intro   : Set             -- introduction form
    Elim    : Intro → A       -- eliminator (matc,h/fold)
    ββ      : ∀ {x : Intro} {y : A} → (Elim x) ≡  y -- β law (here generic identity)
    ηη      : ∀ (a : A) → primId (Elim e';' a) ≡ a -- η law placeholde

-- Instances for Pi, Sigma, Id, Nat, List, Bool, UnivLevel, Universe

-- Pi type: dependent function
Pi : (A : Set) → (A → Set) → Set
Pi A B = ∀ x → B x

Pi-IsType : ∀ {ℓ₁ ℓ₂} (A : Set ℓ₁) (B : A → Set ℓ₂) → IsType (Pi A B)
Pi-IsType A B = record
  { Intro = ∀ {ℓ₁ ℓ₂} -> (A : Set ℓ₁) -> (B : A → Set ℓ₂) → Pi A B
    ; Elim  = λ f → f
    ; ββ    = λ _ → refl
    ; ηη    = λ h → refl }

-- Sigma type: dependent pair
Σ : (A : Set) → (A → Set) → Set
Σ A B = Σ A λ x → B x  -- using built-in Σ from Data.List? define manually:
infixr 4 _,_
data Sigma {ℓ₁ ℓ₂} (A : Set ℓ₁) (B : A → Set ℓ₂) : Set (ℓ₁ ⊔ ℓ₂) where
  _,_ : (x : A) → B x → Sigma A B

Sigma-IsType : ∀ {ℓ₁ ℓ₂} (A : Set ℓ₁) (B : A → Set ℓ₂) → IsType (Sigma A B)
Sigma-IsType A B = record
  { Intro = (λ k → k)       -- church encoding
  ; Elim  = λ p → λ k → caseSigma p k
  ; ββ    = λ _ → refl
  ; ηη    = λ _ → refl }
  where
    R = Set _ -- placeholder
    caseSigma : ∀ {ℓ₁ ℓ₂} {A : Set ℓ₁} {B : A → Set ℓ₂} → Sigma A B →
                 ((x : A) → B x → R) → R
    caseSigma (x , y) k = k x y


-- Identity type (Id)
Id : ∀ {ℓ} (A : Set ℓ) → A → A → Set ℓ
Id A x y = x ≡ y

Id-IsType : ∀ {ℓ} {A : Set ℓ} {x y : A} → IsType (Id A x y)
Id-IsType {A} {x} {y} = record
  { Intro = x ≡ y
  ; Elim  = λ p → λ d → d
  ; ββ    = λ _ → refl
  ; ηη    = λ _ → refl }

-- Church-encoded Nat
-- NatT : Set
-- NatT = ∀ {R : Set} → R → (R → R) → R

-- Nat-IsType : IsType NatT
-- Nat-IsType = record
--   { Intro = NatT
--   ; Elim  = λ n → λ { zeroCase } sucCase → n zeroCase sucCase
--   ; ββ    = λ _ → refl
--   ; ηη    = λ _ → refl }

-- -- List
-- ListT : Set → Set
-- ListT A = ∀ {R : Set} → R → (A → R → R) → R

-- List-IsType : ∀ {ℓ} {A : Set ℓ} → IsType (ListT A)
-- List-IsType {A} = record
--   { Intro = ListT A
--   ; Elim  = λ xs → λ { nilCase } consCase → xs nilCase consCase
--   ; ββ    = λ _ → refl
--   ; ηη    = λ _ → refl }

-- -- Bool
-- BoolT : Set
-- BoolT = Bool

-- Bool-IsType : IsType BoolT
-- Bool-IsType = record
--   { Intro = BoolT × BoolT
--   ; Elim  = λ { (f , t) } → λ b → if b then t else f
--   ; ββ    = λ _ → refl
--   ; ηη    = λ _ → refl }

-- -- Universe levels
-- data UnivLevel : Set where
--   zeroᵤ : UnivLevel
--   sucᵤ  : UnivLevel → UnivLevel

-- UnivLevel-IsType : IsType UnivLevel
-- UnivLevel-IsType = record
--   { Intro = UnivLevel
--   ; Elim  = λ ℓ → ℓ
--   ; ββ    = λ _ → refl
--   ; ηη    = λ _ → refl }

-- -- Universe: level-indexed families
-- Universe : Set₁
-- Universe = Σ UnivLevel λ _ → Set

-- Universe-IsType : IsType Universe
-- Universe-IsType = record
--   { Intro = UnivLevel → Universe
--   ; Elim  = λ u → proj₁ u , proj₂ u
--   ; ββ    = λ _ → refl
--   ; ηη    = λ _ → refl }

-- -- ======================================================================
-- -- Serene expression classes (using records & instance arguments)
-- -- ======================================================================

-- -- HasType: recover static type index
-- record HasType (e : Set) (T : Set) : Set₁ where
--   field typeOf : e → T
-- open HasType public

-- -- Printable
-- record Printable (e : Set) : Set₁ where
--   field print : e → String
-- open Printable public

-- -- Metadata
-- record HasMetadata (e : Set) : Set₁ where
--   field metadata : e → String
-- open HasMetadata public

-- -- Environment
-- record Env (EnvType : Set) (Val : Set) : Set₁ where
--   field lookupVar : EnvType → String → Maybe Val
-- open Env public

-- -- Result of evaluation
-- data Result (E : Set) (V : Set) : Set where
--   result : E → V → Result E V

-- -- Evaluable
-- record Evaluable (e : Set) (V : Set) : Set₁ where
--   field eval : ∀ {EnvT} → {{_ : Env EnvT V}} → EnvT → e → Result e V
-- open Evaluable public

-- -- Expr constraint (not a type, but a syntactic shorthand)
-- -- We can use instance arguments to require multiple records;
-- -- users write e : Expr t by ensuring HasType e t, Printable e, etc.

-- -- Example instance argument usage:
-- -- foo : ∀ {e t} → {{_ : HasType e t}} → e → t
-- -- foo e = typeOf e

-- -- Individual Expr types with complete instance implementations

-- -- Lambda expression wrapping dependent functions
-- record LambdaExpr {ℓ₁ ℓ₂} (A : Set ℓ₁) (B : A → Set ℓ₂) : Set (ℓ₁ ⊔ ℓ₂) where
--   constructor lam
--   field runLambda : Pi A B
-- open LambdaExpr public

-- instance
--   ht-Lambda : ∀ {ℓ₁ ℓ₂} {A : Set ℓ₁} {B : A → Set ℓ₂} → HasType (LambdaExpr A B) (Pi A B)
--   typeOf (lam f) = f

--   pr-Lambda : ∀ {ℓ₁ ℓ₂} {A : Set ℓ₁} {B : A → Set ℓ₂} → Printable (LambdaExpr A B)
--   print (lam _) = "<lambda>"

--   md-Lambda : ∀ {ℓ₁ ℓ₂} {A : Set ℓ₁} {B : A → Set ℓ₂} → HasMetadata (LambdaExpr A B)
--   metadata _ = "LambdaExpr"

--   ev-Lambda : ∀ {EnvT V ℓ₁ ℓ₂} {A : Set ℓ₁} {B : A → Set ℓ₂}
--             → {{_ : Env EnvT V}}
--             → Evaluable (LambdaExpr A B) V
--   eval env e = result e e

-- -- Natural number expressions
-- data NatExpr : Set where
--   zeroE : NatExpr
--   sucE  : NatExpr → NatExpr

-- instance
--   ht-Nat : HasType NatExpr ℕ
--   typeOf _ = zero

--   pr-Nat : Printable NatExpr
--   print zeroE    = "0"
--   print (sucE n) = "(succ " ++ print n ++ ")"

--   md-Nat : HasMetadata NatExpr
--   metadata _ = "NatExpr"

--   ev-Nat : ∀ {EnvT V} → {{_ : Env EnvT V}} → Evaluable NatExpr ℕ
--   eval _ zeroE    = result zeroE zero
--   eval env (sucE n) with eval env n
--   ... | result _ v = result (sucE n) (suc v)

-- -- List expressions
-- data ListExpr {ℓ} (A : Set ℓ) : Set (ℓ ⊔ lsuc ℓ) where
--   nilE  : ListExpr A
--   consE : A → ListExpr A → ListExpr A

-- instance
--   ht-List : ∀ {ℓ} {A : Set ℓ} → HasType (ListExpr A) (List A)
--   typeOf _ = []

--   pr-List : ∀ {ℓ} {A : Set ℓ} → Printable (ListExpr A)
--   print nilE         = "[]"
--   print (consE x xs) = "[" ++ print x ++ ",... ]"

--   md-List : ∀ {ℓ} {A : Set ℓ} → HasMetadata (ListExpr A)
--   metadata _ = "ListExpr"

--   ev-List : ∀ {EnvT V ℓ} {A : Set ℓ} → {{_ : Env EnvT V}} → Evaluable (ListExpr A) (List V)
--   eval _ nilE = result nilE []
--   eval env (consE x xs) with eval env xs | eval env (lam _)
--   ... | result _ vs | result _ v = result (consE x xs) (v ∷ vs)

-- -- Bool expressions
-- data BoolExpr : Set where
--   falseE : BoolExpr
--   trueE  : BoolExpr

-- instance
--   ht-Bool : HasType BoolExpr Bool
--   typeOf _ = Bool

--   pr-Bool : Printable BoolExpr
--   print falseE = "false"
--   print trueE  = "true"

--   md-Bool : HasMetadata BoolExpr
--   metadata _ = "BoolExpr"

--   ev-Bool : ∀ {EnvT V} → {{_ : Env EnvT V}} → Evaluable BoolExpr Bool
--   eval _ falseE = result falseE false
--   eval _ trueE  = result trueE true

-- -- Universe and Level expressions
-- record UnivLevelExpr : Set where
--   constructor lvlE
--   field runLevel : UnivLevel
-- open UnivLevelExpr public

-- instance
--   ht-Level : HasType UnivLevelExpr UnivLevel
--   typeOf (lvlE l) = l

--   pr-Level : Printable UnivLevelExpr
--   print (lvlE zeroᵤ) = "0ᵤ"
--   print (lvlE (sucᵤ l)) = "(sucᵤ " ++ print (lvlE l) ++ ")"

--   md-Level : HasMetadata UnivLevelExpr
--   metadata _ = "UnivLevelExpr"

--   ev-Level : ∀ {EnvT V} → {{_ : Env EnvT V}} → Evaluable UnivLevelExpr UnivLevel
--   eval _ e@(lvlE l) = result e l

-- record UniverseExpr : Set where
--   constructor univE
--   field runUniv : Universe
-- open UniverseExpr public

-- instance
--   ht-Universe : HasType UniverseExpr Universe
--   typeOf (univE u) = u

--   pr-Universe : Printable UniverseExpr
--   print (univE (l , _)) = "Universe at " ++ print (lvlE l)

--   md-Universe : HasMetadata UniverseExpr
--   metadata _ = "UniverseExpr"

--   ev-Universe : ∀ {EnvT V} → {{_ : Env EnvT V}} → Evaluable UniverseExpr Universe
--   eval _ e@(univE u) = result e u
