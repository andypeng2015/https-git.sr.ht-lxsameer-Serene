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
#lang racket
(provide serene-lexer
         make-tokenizer)
(require brag/support
         (prefix-in : br-parser-tools/lex-sre)
         br-parser-tools/lex)

(define-lex-abbrevs
  [digit (:/ #\0 #\9)]
  [serene-whitespace (:or #\newline #\return #\tab #\space #\vtab "\n")]
  [terminals (char-set "[]()#'\"`,@%^; ")]
  [initial (char-complement (char-set "\n\t\r!#$%\"[](){}'`; "))] ;; Firt char in asymbol
  [subsequent (char-complement (char-set "[]()#'\"`,@%^; \n\t"))] ;; Rest of the chars in a symbol
  [comment (:: #\; (:* (:~ #\newline)) #\newline)]
  [num2 (:: prefix2 complex2)]
  [complex2 (:or real2
                 (:: real2 "@" real2)
                 (:: real2 "+" ureal2 "i")
                 (:: real2 "-" ureal2 "i")
                 (:: real2 "+i")
                 (:: real2 "-i")
                 (:: "+" ureal2 "i")
                 (:: "-" ureal2 "i")
                 (:: "+i")
                 (:: "-i"))]
  [real2 (:: sign ureal2)]
  [ureal2 (:or uinteger2 (:: uinteger2 "/" uinteger2))]
  [uinteger2 (:: (:+ digit2) (:* #\#))]
  [prefix2 (:or (:: radix2 exactness)
                (:: exactness radix2))]
  [radix2 "#b"]
  [digit2 (:or "0" "1")]
  [num8 (:: prefix8 complex8)]
  [complex8 (:or real8
                 (:: real8 "@" real8)
                 (:: real8 "+" ureal8 "i")
                 (:: real8 "-" ureal8 "i")
                 (:: real8 "+i")
                 (:: real8 "-i")
                 (:: "+" ureal8 "i")
                 (:: "-" ureal8 "i")
                 (:: "+i")
                 (:: "-i"))]
  [real8 (:: sign ureal8)]
  [ureal8 (:or uinteger8 (:: uinteger8 "/" uinteger8))]
  [uinteger8 (:: (:+ digit8) (:* #\#))]
  [prefix8 (:or (:: radix8 exactness)
                (:: exactness radix8))]
  [radix8 "#o"]
  [digit8 (:/ "0" "7")]

  [num10 (:: prefix10 complex10)]
  [complex10 (:or real10
                  (:: real10 "@" real10)
                  (:: real10 "+" ureal10 "i")
                  (:: real10 "-" ureal10 "i")
                  (:: real10 "+i")
                  (:: real10 "-i")
                  (:: "+" ureal10 "i")
                  (:: "-" ureal10 "i")
                  (:: "+i")
                  (:: "-i"))]
  [real10 (:: sign ureal10)]
  [ureal10 (:or uinteger10 (:: uinteger10 "/" uinteger10) decimal10)]
  [uinteger10 (:: (:+ digit10) (:* #\#))]
  [prefix10 (:or (:: radix10 exactness)
                 (:: exactness radix10))]
  [radix10 (:? "#d")]
  [digit10 digit]
  [decimal10 (:or (:: uinteger10 suffix)
                  (:: #\. (:+ digit10) (:* #\#) suffix)
                  (:: (:+ digit10) #\. (:* digit10) (:* #\#) suffix)
                  (:: (:+ digit10) (:+ #\#) #\. (:* #\#) suffix))]

  [num16 (:: prefix16 complex16)]
  [complex16 (:or real16
                  (:: real16 "@" real16)
                  (:: real16 "+" ureal16 "i")
                  (:: real16 "-" ureal16 "i")
                  (:: real16 "+i")
                  (:: real16 "-i")
                  (:: "+" ureal16 "i")
                  (:: "-" ureal16 "i")
                  "+i"
                  "-i")]
  [real16 (:: sign ureal16)]
  [ureal16 (:or uinteger16 (:: uinteger16 "/" uinteger16))]
  [uinteger16 (:: (:+ digit16) (:* #\#))]
  [prefix16 (:or (:: radix16 exactness)
                 (:: exactness radix16))]
  [radix16 "#x"]
  [digit16 (:or digit (:/ #\a #\f) (:/ #\A #\F))]


  [suffix (:or "" (:: exponent-marker sign (:+ digit10)))]
  [exponent-marker (:or "e" "s" "f" "d" "l")]
  [sign (:or "" "+" "-")]
  [exactness (:or "" "#i" "#e")])

(define get-string-token
  (lexer
   [(:~ #\" #\\) (cons (car (string->list lexeme))
                       (get-string-token input-port))]
   [(:: #\\ #\\) (cons #\\ (get-string-token input-port))]
   [(:: #\\ #\") (cons #\" (get-string-token input-port))]
   [#\" null]))

(define serene-lexer
  ;; This lexer sets a token 'eof when it reaches (eof)
  (lexer-srcloc
   [(:+ serene-whitespace) (token 'SPACE #:skip? #t)]
   [comment (token 'COMMENT #:skip? #t)]
   ;; Characters are like #A
   [(:: #\% any-char) (token 'CHAR (substring lexeme 1 2))]

   [#\' (token 'QUOTE lexeme)]
   [#\` (token 'QUASIQUOTE lexeme)]
   [#\[ (token 'OPEN-BRACKET lexeme)]
   [#\] (token 'CLOSE-BRACKET lexeme)]
   [#\{ (token 'OPEN-CURLY lexeme)]
   [#\} (token 'CLOSE-CURLY lexeme)]
   [#\( (token 'OPEN-PAREN lexeme)]
   [#\) (token 'CLOSE-PAREN lexeme)]
   ["," (token'UNQUOTE)]
   [",@" (token'UNQUOTE-SPLICING)]

   [num2 (token 'BINARY (string->number lexeme 2))]
   [num8 (token 'OCTAL (string->number lexeme 8))]
   [num10 (token 'DECIMAL (string->number lexeme 10))]
   [num16 (token 'HEX (string->number lexeme 16))]
   ;; We read strings via racket strings
   [#\" (token 'STRING (list->string (get-string-token input-port)))]

   ;; Normal symbols
   [(:: initial (:* subsequent)) (token 'SYMBOL lexeme)]))


(define (make-tokenizer ip [path #f])
  (port-count-lines! ip)
  (lexer-file-path path)
  (define (next-token) (serene-lexer ip))
  next-token)

(module+ test
  (require rackunit)
  (define (lex str)
    (apply-port-proc serene-lexer str))

  ;; Just work Repl testing
  ;; (lex "\"sameer \" ")

  (check-equal?
   (lex "") empty)
  (check-equal?
   (lex " ")
   (list (srcloc-token (token 'SPACE #:skip? #t)
                       (srcloc 'string 1 0 1 1))))

  (check-equal?
   (lex "       ")
   (list (srcloc-token (token 'SPACE #:skip? #t)
                       (srcloc 'string 1 0 1 7))))

  (check-equal?
   (lex "sym") (list (srcloc-token
                      (token 'SYMBOL "sym")
                      (srcloc 'string 1 0 1 3))))

  (check-equal?
   (lex "foo bar")
   (list
    (srcloc-token
     (token-struct 'SYMBOL "foo" #f #f #f #f #f)
     (srcloc 'string 1 0 1 3))
    (srcloc-token
     (token-struct 'SPACE #f #f #f #f #f #t)
     (srcloc 'string 1 3 4 1))
    (srcloc-token
     (token-struct 'SYMBOL "bar" #f #f #f #f #f)
     (srcloc 'string 1 4 5 3))))

  (check-equal?
   (lex "   'Something   ")
   (list
    (srcloc-token
     (token-struct 'SPACE #f #f #f #f #f #t)
     (srcloc 'string 1 0 1 3))
    (srcloc-token
     (token-struct 'QUOTE "'" #f #f #f #f #f)
     (srcloc 'string 1 3 4 1))
    (srcloc-token
     (token-struct 'SYMBOL "Something" #f #f #f #f #f)
     (srcloc 'string 1 4 5 9))
    (srcloc-token
     (token-struct 'SPACE #f #f #f #f #f #t)
     (srcloc 'string 1 13 14 3))))

  (check-equal?
   (lex "  [ `Something }foo  ")

   (list
    (srcloc-token
     (token-struct 'SPACE #f #f #f #f #f #t)
     (srcloc 'string 1 0 1 2))
    (srcloc-token
     (token-struct 'OPEN-BRACKET "[" #f #f #f #f #f)
     (srcloc 'string 1 2 3 1))
    (srcloc-token
     (token-struct 'SPACE #f #f #f #f #f #t)
     (srcloc 'string 1 3 4 1))
    (srcloc-token
     (token-struct 'QUASIQUOTE "`" #f #f #f #f #f)
     (srcloc 'string 1 4 5 1))
    (srcloc-token
     (token-struct 'SYMBOL "Something" #f #f #f #f #f)
     (srcloc 'string 1 5 6 9))
    (srcloc-token
     (token-struct 'SPACE #f #f #f #f #f #t)
     (srcloc 'string 1 14 15 1))
    (srcloc-token
     (token-struct 'CLOSE-CURLY "}" #f #f #f #f #f)
     (srcloc 'string 1 15 16 1))
    (srcloc-token
     (token-struct 'SYMBOL "foo" #f #f #f #f #f)
     (srcloc 'string 1 16 17 3))
    (srcloc-token
     (token-struct 'SPACE #f #f #f #f #f #t)
     (srcloc 'string 1 19 20 2))))

  (check-equal?
   (lex "23423")
   (list
    (srcloc-token
     (token-struct 'DECIMAL 23423 #f #f #f #f #f)
     (srcloc 'string 1 0 1 5))))

  (check-equal?
   (lex "423.234")
   (list
    (srcloc-token
     (token-struct 'DECIMAL 423.234 #f #f #f #f #f)
     (srcloc 'string 1 0 1 7))))

  (check-equal?
   (lex ".234")
   (list
    (srcloc-token
     (token-struct 'DECIMAL 0.234 #f #f #f #f #f)
     (srcloc 'string 1 0 1 4))))

  (check-equal?
   (lex "-34")
   (list
    (srcloc-token
     (token-struct 'DECIMAL -34 #f #f #f #f #f)
     (srcloc 'string 1 0 1 3))))

  (check-equal?
   (lex "#b100111")
   (list
    (srcloc-token
     (token-struct 'BINARY 39 #f #f #f #f #f)
     (srcloc 'string 1 0 1 8))))

  (check-equal?
   (lex "sym[foo")
   (list
    (srcloc-token
     (token-struct 'SYMBOL "sym" #f #f #f #f #f)
     (srcloc 'string 1 0 1 3))
    (srcloc-token
     (token-struct 'OPEN-BRACKET "[" #f #f #f #f #f)
     (srcloc 'string 1 3 4 1))
    (srcloc-token
     (token-struct 'SYMBOL "foo" #f #f #f #f #f)
     (srcloc 'string 1 4 5 3)))))
