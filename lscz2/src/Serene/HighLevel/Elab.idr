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
module Serene.HighLevel.Elab

import Serene.Core
import Serene.HighLevel.Expression
import Serene.Graph
import Serene.TT.Term as TT

||| Local context for elaboration
public export
Ctx : Type
Ctx = List Name

todo : Metadata -> ResultIO Term
todo m = failure m TODO "Not implemented yet"

export
elaborate : Namespace -> Ctx -> Expr -> ResultIO Term
elaborate ns ctx (Sym m x) = todo m
elaborate ns ctx (Lit m (LitInt i)) = ok $ TT.Lit m $ TT.LitInt i
elaborate ns ctx (Lit m (LitStr str)) = ok $ TT.Lit m $ TT.LitStr str
elaborate ns ctx (Lit m (LitFloat dbl)) = ok $ TT.Lit m $ TT.LitFloat dbl
elaborate ns ctx (Hole m str) = todo m
elaborate ns ctx (App m y z) =  todo m
elaborate ns ctx (Lam m xs y) = todo m
elaborate ns ctx (Pi m xs y) = todo m
elaborate ns ctx (Let m xs y) = todo m
elaborate ns ctx (Def m y z) = todo m
elaborate ns ctx (DefType m y xs ys) = todo m
elaborate ns ctx (Case m y xs) = todo m
elaborate ns ctx (Universe m k) = todo m
elaborate ns ctx (Sigma m xs y) = todo m
elaborate ns ctx (IdType m y z) = todo m
elaborate ns ctx (Refl m) = todo m
elaborate ns ctx (Keyword m str) = todo m
elaborate ns ctx (Seq m xs) = todo m
elaborate ns ctx (Quote m y) = todo m
elaborate ns ctx (Quasiquote m y) = todo m
elaborate ns ctx (Unquote m y) = todo m
elaborate ns ctx (UnquoteSplice m y) = todo m
