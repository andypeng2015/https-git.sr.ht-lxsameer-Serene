#!/usr/bin/env scheme-script
;; -*- mode: scheme; coding: utf-8 -*-; geiser-scheme-implementation: chez !#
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
#!r6rs

(import (rnrs (6)) (bootstrap))

(import (chezscheme))


;; (define (iterate-chars file-path in-port)
;;   (let loop ((ch (read-char in-port)))
;;     (unless (eof-object? ch)
;;       ;; Chez Scheme provides port-line and port-column for source positions.
;;       (let ((line   (port-line in-port))
;;             (column (port-column in-port)))
;;         (printf "~a: '~c' at line ~a, column ~a\n"
;;                 file-path ch line column))
;;       (loop (read-char in-port)))))

;; ;; process-file: string -> void
;; ;; Opens the file at file-path and iterates through all chars.
;; (define (process-file file-path)
;;   (call-with-input-file file-path
;;     (lambda (in-port)
;;       (iterate-chars file-path in-port))))

;;(process-file "/home/lxsameer/parser")
