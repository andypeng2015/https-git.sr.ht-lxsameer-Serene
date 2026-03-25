module Serene.Reader

import Data.List
import Data.List1
import Data.String


--------------------------------------------------------------------------------
-- Syntax
--------------------------------------------------------------------------------

public export
data Number
 = I64 Integer

public export
data Syntax
  = SList   (List Syntax)
  | SSymbol String
  | SNumber Number
  | SFloat  Double
  | SString String
  | SQuote  Syntax
