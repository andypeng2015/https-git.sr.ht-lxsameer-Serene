;; Serene programming language
;; Copyright (C) 2019-2025 Sameer Rahmani <lxsameer@lxsameer.com>
;;
;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.
;;
;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.
;;
;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.
#lang brag
@lscz-module-body : expr*

@expr : atom | slist | sseq | squote | squasiquote | shashmap | sunquote | sunquote-splicing | sstring

sbinary : BINARY
soctal : OCTAL
sdecimal : DECIMAL
shex : HEX
ssymbol : SYMBOL
snumber : sbinary
       | soctal
       | sdecimal
       | shex
@atom : snumber | ssymbol | schar
sstring : STRING
slist : /OPEN-PAREN expr* /CLOSE-PAREN
sseq :  /OPEN-BRACKET expr* /CLOSE-BRACKET
shashmap : /OPEN-CURLY expr* /CLOSE-CURLY
squote : /QUOTE expr
squasiquote : /QUASIQUOTE expr
sunquote : /UNQUOTE expr
sunquote-splicing : /UNQUOTE-SPLICING expr
schar : CHAR
