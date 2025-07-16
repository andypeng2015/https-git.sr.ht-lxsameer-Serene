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
  (require syntax/readerr
           racket/port)
  (provide (rename-out [serene-read-syntax read-syntax]))


  (define (serene-read in)
    (parameterize ([current-readtable (make-serene-readtable)])
      (read in)))

  (define (serene-read-syntax src in)
    (parameterize ([current-readtable (make-serene-readtable)])
      (read-syntax src in)))

  (define (make-serene-readtable)
    (make-readtable (current-readtable)
                    #\[ 'terminating-macro read-seq))


  (define (read-seq char port source line column position)
    ;; Read expressions until we find a closing bracket
    (define expressions '())

    (let loop ()
      (define next-char (peek-char port))
      (cond
        [(eof-object? next-char)
         (error 'read-square-bracket "unexpected end of file, expected ']'")]
        [(char=? next-char #\])
         ;; Consume the closing bracket
         (read-char port)
          (vvvector (reverse expressions))]
        [(char-whitespace? next-char)
         ;; Skip whitespace
         (read-char port)
         (loop)]
        [else
         ;; Read the next expression
         (define expr (read port))
         (set! expressions (cons expr expressions))
         (loop)])))

  ;; Convenience macro to use the square bracket readtable
  (define-syntax-rule (with-square-brackets body ...)
    (parameterize ([current-readtable (make-serene-readtable)])
      body ...))



(with-square-brackets
  (define my-list (read (open-input-string "[1 2 3 [a b] (1 . 2) 5]")))
  (displayln (format "Read: ~a" my-list)))

(with-square-brackets
  (define expressions (read (open-input-string "[(+ 1 2) (* 3 4) (1 . 2) (/ 10 2)]")))
  (displayln (format "Expressions: ~a" expressions))
  (displayln (format "Results: ~a" (map eval expressions))))

  )

(module+ test
  (require rackunit)

  ;; Test the reader with different inputs
  (define (test-read-string str)
    (with-square-brackets
      (read (open-input-string str))))

  ;; Basic tests
  (check-equal? (test-read-string "[1 2 3]") '(1 2 3))
  (check-equal? (test-read-string "[a b c]") '(a b c))
  (check-equal? (test-read-string "[]") '())
  (check-equal? (test-read-string "[+ 1 2]") '(+ 1 2))

  ;; Nested expressions
  (check-equal? (test-read-string "[(+ 1 2) (* 3 4)]") '((+ 1 2) (* 3 4)))

  ;; Mixed types
  (check-equal? (test-read-string "[1 \"hello\" symbol]") '(1 "hello" symbol))

  (displayln "All tests passed!"))
