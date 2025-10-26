;;; Directory Local Variables            -*- no-byte-compile: t -*-
;;; For more information see (info "(emacs) Directory Variables")

((c++-ts-mode .
              ((eval .
                     (progn
                           (setq compile-command (format "meson compile -C %s/build" (project-root (project-current))))))))
 (c-ts-mode .
              ((eval .
                     (progn
                           (setq compile-command (format "meson compile -C %s/build" (project-root (project-current)))))))))
