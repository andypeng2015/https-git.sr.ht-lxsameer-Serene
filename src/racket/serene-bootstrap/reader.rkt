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
(module reader racket
  (require syntax/strip-context
           "lexer.rkt"
           "parser.rkt")
  (provide (rename-out [serene-read-syntax read-syntax]))

  (define (serene-read-syntax path port)
    (let ([parse-tree (parse path (make-tokenizer port path))])
      (strip-context
       #`(module serene-bootstrap-mod serene-bootstrap/expander
           #,parse-tree))))

  (module+ test

    ;; This is just for manual testing
    (serene-read-syntax
     #f
     (open-input-string
      "33 (lambda [x] {:name \"ssam#\neer\"} ((print %c) a) (+ 'hh 2))"))))
