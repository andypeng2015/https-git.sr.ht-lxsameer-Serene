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
@program : expr*

@expr : atom | list | seq | quote | quasiquote | hashmap | unquote | unquote-splicing | string

binary : BINARY
octal : OCTAL
decimal : DECIMAL
hex : HEX
symbol : SYMBOL
number : binary
       | octal
       | decimal
       | hex
@atom : number | symbol | char
string : STRING
list : /OPEN-PAREN expr* /CLOSE-PAREN
seq :  /OPEN-BRACKET expr* /CLOSE-BRACKET
hashmap : /OPEN-CURLY expr* /CLOSE-CURLY
quote : /QUOTE expr
quasiquote : /QUASIQUOTE expr
unquote : /UNQUOTE expr
unquote-splicing : /UNQUOTE-SPLICING expr
char : CHAR
