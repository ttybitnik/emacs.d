;;; tty-func-beframe.el --- Beframe -*- lexical-binding: t -*-

;;; Commentary:

;; Beframe-mode related tunings.

;;; Code:

(require-package 'beframe)

;;* Variables:

;;* Functions:

(defun beframe-consult-buffer-list (&optional frame)
  "Return the list of buffers from `beframe-buffer-names' sorted by visibility.
With optional argument FRAME, return the list of buffers of FRAME."
  (beframe-buffer-list frame :sort #'beframe-buffer-sort-visibility))

(defun beframe-assume-erc-buffers/ttybitnik ()
  "Assume all ERC buffers into the ERC frame, or current frame."
  (interactive)
  (beframe-assume-buffers-matching-regexp
   (or (seq-find (lambda (f) (equal (frame-parameter f 'name) "ERC"))
                 (frame-list))
       (selected-frame))
   "\\`#\\|libera\\.chat"))

(defun beframe-assume-erc-after-connect/ttybitnik (&rest _)
  "Assume ERC buffers into the ERC frame shortly after connecting."
  (run-with-timer 10 nil 'beframe-assume-erc-buffers/ttybitnik))

;;* Main:

(setq beframe-global-buffers '("*scratch*" "*Messages*"
                               "*Backtrace*" "*dashboard*"))
(setq consult-buffer-list-function 'beframe-consult-buffer-list)
(setq beframe-create-frame-scratch-buffer nil)
(setq beframe-functions-in-frames '(project-prompt-project-dir))

(beframe-mode 1)

;;* Bindings:

;;* Hooks:

(add-hook 'erc-after-connect 'beframe-assume-erc-after-connect/ttybitnik)

;;* Appearance:


(provide 'tty-func-beframe)

;;; tty-func-beframe.el ends here
