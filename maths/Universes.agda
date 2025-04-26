{-# OPTIONS --without-K --exact-split --safe --auto-inline #-}

module Universes where


open import Agda.Primitive public
 renaming (
   -- We speak of universes rather than of levels.
     Level to Universe
   -- Our first universe is called U₀
   ; lzero to U₀
   ; lsuc to _⁺        -- The universe after U is U⁺
   ; Setω to Uω        -- There is a universe Uω strictly above U₀, U₁, ⋯ , Uₙ ⋯
) using    (_⊔_)       -- Least upper bound of two universes, e.g. 𝓤₀ ⊔ 𝓤₁ is 𝓤₁

Type = λ ℓ → Set ℓ

_̇ : (U : Universe) → Type (U⁺)

U ̇  = Type U

𝓤₁ = 𝓤₀ ⁺
𝓤₂ = 𝓤₁ ⁺
𝓤₃ = 𝓤₂ ⁺

_⁺⁺ : Universe → Universe
𝓤 ⁺⁺ = 𝓤 ⁺ ⁺

universe-of : {𝓤 : Universe} (X : 𝓤 ̇ ) → Universe
universe-of {𝓤} X = 𝓤


infix  1 _̇
