#lang racket/base

(module+ test
  (require rackunit))
;; See the current version of the racket style guide here:
;; http://docs.racket-lang.org/style/index.html


(module+ test
  ;; Any code in this `test` submodule runs when this file is run using
  ;; `raco test`. The code here does not run when this file is
  ;; required by another module.
  ;; Check example:
  (check-equal? (+ 2 2) 4))

(module+ main
  (require racket/cmdline)
  (define who (box "world"))
  (command-line
    #:program "my-program"
    #:once-each
    [("-n" "--name") name "Who to say hello to" (set-box! who name)]
    #:args ()
    (printf "hello ~a~n" (unbox who))))
