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
#lang info

(define collection 'multi)
(define version "0.0.0")
;; (define setup-collects '("src/racket/serene-bootstrap"))
(define deps '("base")) ;;  "brag" "br-parser-tools-lib"
(define build-deps '("scribble-lib" "racket-doc" "rackunit-lib"))
(define scribblings '(("docs/serene/serene.scrbl" ())))
(define pkg-desc "A dependently typed Lispy language")

(define pkg-authors '(lxsameer))
(define license '(GPL-3-or-later))
