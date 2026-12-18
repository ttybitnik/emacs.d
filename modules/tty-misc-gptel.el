;;; tty-misc-gptel.el --- Gptel -*- lexical-binding: t -*-

;;; Commentary:
;; Gptel-mode related tunings.

;;; Code:

(require-package 'gptel)

;;* Variables:

(defconst gptel-d/ttybitnik
  (expand-file-name (file-name-as-directory "gptel") assets-d/ttybitnik)
  "Absolute name of gptel directory.")

(defconst gemini-4-hydrogen
  '(gemini-4-hydrogen
    :description "Fast, efficient Gemini 4 model for everyday workflows"
    :capabilities (tool-use json media audio video)
    :mime-types ("image/png" "image/jpeg" "image/webp" "image/heic"
                 "image/heif" "application/pdf" "text/plain" "text/csv"
                 "text/html" "audio/mpeg" "audio/wav" "audio/ogg"
                 "audio/flac" "audio/aac" "audio/mp3" "video/mp4"
                 "video/mpeg" "video/avi" "video/quicktime" "video/webm")
    :context-window 1048
    :input-cost 1.50
    :output-cost 7.50
    :cutoff-date "2026-03")
  "Model specification cons cell for `gemini-4-hydrogen' in `gptel'.")

(defvar gptel-backend-gemini/ttybitnik
  (gptel-make-gemini "Gemini"
    :key #'gptel-api-key-from-auth-source
    :stream t
    :models `(gemini-3.5-flash-lite
              gemini-3.5-flash
              gemini-4-hydrogen))
  "Gemini backend instance for gptel.")

(defconst deepseek-flash
  '(deepseek-flash
    :description "DeepSeek V4.1 Flash, fast and efficient"
    :capabilities (tool-use json media reasoning url)
    :mime-types ("image/jpeg" "image/png" "image/gif" "image/webp")
    :context-window 1000
    :input-cost 0.15
    :output-cost 0.6
    :cutoff-date "2026-12")
  "Model specification cons cell for `deepseek-flash' in `gptel'.")

(defvar gptel-backend-deepseek/ttybitnik
  (gptel-make-deepseek "DeepSeek"
    :key #'gptel-api-key-from-auth-source
    :stream t
    :models `(deepseek-flash))
  "DeepSeek backend instance for gptel.")

;;* Functions:

(defun gptel-setup-yank-media/ttybitnik ()
  "Use file links for yanked images in temporary `gptel' buffers."
  (when (and (derived-mode-p 'org-mode)
             (not (buffer-file-name)))
    (setq-local org-yank-image-save-method "/tmp/gptel-media/")
    (setq-local org-link-file-path-type 'absolute)))

(defun gptel-read-preset-system/ttybitnik (filename)
  "Read `gptel' preset system contents of FILENAME."
  (with-temp-buffer
    (insert-file-contents (expand-file-name filename gptel-d/ttybitnik))
    (string-trim (buffer-string))))

;;* Main:

(setq gptel-default-mode 'org-mode)
(setq gptel-model 'gemini-3.5-flash-lite)
(setq gptel-backend gptel-backend-gemini/ttybitnik)

(setq gptel-prompt-prefix-alist
      '((markdown-mode . "### ")
        (org-mode . "*** ")
        (text-mode . "### ")))

(setq gptel-response-prefix-alist
      '((markdown-mode . "")
        (org-mode . "")
        (text-mode . "")))

(gptel-make-preset 'org-base
  :description "Base Org-mode formatting"
  :system (gptel-read-preset-system/ttybitnik "org-base.txt"))

(gptel-make-preset 'commit
  :description "Conventional Commits message generator from Git/Magit diffs"
  :backend "Gemini"
  :model 'gemini-3.5-flash-lite
  :tools nil
  :context nil
  :temperature 0.1
  :stream t
  :system (gptel-read-preset-system/ttybitnik "commit.txt"))

(gptel-make-preset 'tutor
  :description "Step-by-step STEM tutor from first principles"
  :parents '(org-base)
  :backend "Gemini"
  :model 'gemini-3.5-flash
  :tools nil
  :context nil
  :temperature 0.4
  :stream t
  :system `(:append ,(concat " " (gptel-read-preset-system/ttybitnik "tutor.txt"))))

(gptel-make-preset 'code-review
  :description "Audit code for security, memory safety, UB, and refactoring"
  :parents '(org-base)
  :backend "Gemini"
  :model 'gemini-4-hydrogen
  :tools nil
  :context nil
  :temperature 0.2
  :stream t
  :system `(:append ,(concat " " (gptel-read-preset-system/ttybitnik "code-review.txt"))))

(gptel-make-preset 'algo
  :description "Analyze algorithms, data structures, and asymptotic bounds"
  :parents '(org-base)
  :backend "Gemini"
  :model 'gemini-4-hydrogen
  :tools nil
  :context nil
  :temperature 0.2
  :stream t
  :system `(:append ,(concat " " (gptel-read-preset-system/ttybitnik "algo.txt"))))

(gptel-make-preset 'proof
  :description "Verify mathematical and CS proofs, invariants, and counterexamples"
  :parents '(org-base)
  :backend "Gemini"
  :model 'gemini-4-hydrogen
  :tools nil
  :context nil
  :temperature 0.3
  :stream t
  :system `(:append ,(concat " " (gptel-read-preset-system/ttybitnik "proof.txt"))))

;;* Bindings:

(global-set-key (kbd "C-c g g") 'gptel)
(global-set-key (kbd "C-c g m") 'gptel-menu)
(global-set-key (kbd  "C-c g r") 'gptel-rewrite)
(global-set-key (kbd "C-c g RET") 'gptel-send)

;;* Hooks:

(add-hook 'gptel-mode-hook 'visual-line-mode)
(add-hook 'gptel-post-stream-hook 'gptel-auto-scroll)
(add-hook 'gptel-post-response-functions 'gptel-end-of-response)
(add-hook 'gptel-mode-hook 'gptel-setup-yank-media/ttybitnik)

;;* Appearance:


(provide 'tty-misc-gptel)

;;; tty-misc-gptel.el ends here
