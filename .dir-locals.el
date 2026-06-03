;;; Directory Local Variables            -*- no-byte-compile: t -*-
;;; For more information see (info "(emacs) Directory Variables")

(
 (c++-ts-mode . ((eval . (progn
                           (setq compile-command
                                 (format "meson compile -C %s/runtime/build"
                                         (project-root (project-current))))))))
 (c-ts-mode . ((eval . (progn
                         (define-key c-ts-mode-map (kbd "C-c C-a") #'eglot-code-actions)
                         (flycheck-mode -1)
                         (setq compile-command
                               (format "meson compile -C %s/build"
                                       (project-root (project-current))))))))
 (haskell-mode . ((eval . (progn
                            (setq haskell-process-args-cabal-repl '("test:test-serene"))))))
 (idris2-mode . ((eval . (progn
                           (setq idris2-load-packages '("contrib")))))))
