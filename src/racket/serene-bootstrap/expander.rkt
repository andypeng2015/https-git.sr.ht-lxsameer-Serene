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

(require
 (for-syntax racket)
 (for-syntax syntax/parse))
(provide (rename-out [new-module-begin #%module-begin]))

(define-syntax (new-module-begin stx)
  (syntax-parse stx
    [(_ (progn:id es:expr))
     #`(#%module-begin
        (begin
          (display (format ">> ~a" es))
          (interp es)))]
    [(_ e) #'(error 'serene-bootstrap "Expected a progn at top level expression, but found ~a"
                    (cdr e))]))

(define (interp e env)
  (match e
    [(? symbol?) (dict-ref env e)]
    [(? integer?) e]
    [(? boolean?) e]
    [(or `(lambda (,x : ,_) ,e)
         `(lambda (,x) ,e))
     (lambda (v)
       (define env^ (dict-copy env))
       (dict-set! env^ x v)
       (interp e env^))]
    [`(letrec ([,xs : ,As = ,es] ...)
        ,e)
     (for ([x xs]
           [e es])
       (dict-set! env x (interp e env)))
     (interp e env)]
    [`(if ,e1 ,e2 ,e3)
     (if (interp e1 env)
         (interp e2 env)
         (interp e3 env))]
    [`(,prim-op ,es ...)
     #:when (memq prim-op '(- + * zero?))
     (apply (eval prim-op (module->namespace 'racket/base))
            (map (curryr interp env) es))]
    [`(,e1 ,e2)
     ((interp e1 env) (interp e2 env))]
    [_ (error 'interp "Invalid expression: ~a" e)]))
