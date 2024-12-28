-- |
-- Module      :  Serene
-- Copyright   :  (c) Sameer Rahmani 2019-2024,
-- License     :  GPL-3.0-only (see the file LICENSE)
--
-- Maintainer  :  lxsameer@gnu.org
-- Stability   :  alpha
-- Portability :  portable
module Serene.Diagnostics where

-- instance HasHints Void Text where
--   hints _ = []

-- foo :: IO ()
-- foo = do
--   res <- parseFile (allExprs <* eof) "/home/lxsameer/.tmp/blah"
--   content <- fmap toString fileContent
--   case res of
--     Left errBundle ->
--       let diag = errorDiagnosticFromBundle hint "msg2" Nothing errBundle
--           diag' = addFile diag file content
--        in printDiagnostic stderr WithUnicode (TabSize 4) defaultStyle diag'
--     Right result -> print result
--   where
--     hint = Just "msg1" :: Maybe Text
--     file = "/home/lxsameer/.tmp/blah" :: String
--     fileContent = decodeUtf8 <$> readFileLBS (toString file) :: IO Text
