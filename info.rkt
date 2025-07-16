#lang info

(define collection 'multi)
(define version (getenv "SERENE_VERSION"))
(define deps '("base" "brag" "br-parser-tools-lib"))
(define build-deps '("scribble-lib" "racket-doc" "rackunit-lib"))
(define scribblings '(("docs/serene/serene.scrbl" ())))
(define setup-collects '("src/racket/serene-lang"))
(define pkg-desc "A dependently typed Lispy language")

(define pkg-authors '(lxsameer))
(define license '(GPL-3-or-later))
