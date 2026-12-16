;;; tty-misc-gptel.el --- Gptel -*- lexical-binding: t -*-

;;; Commentary:
;; Gptel-mode related tunings.

;;; Code:

(require-package 'gptel)

;;* Variables:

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

;;* Functions:

(defun gptel-setup-yank-media/ttybitnik ()
  "Use file: links for yanked images in gptel buffers so gptel tracks them."
  (when (and (derived-mode-p 'org-mode)
             (not (buffer-file-name)))
    (setq-local org-yank-image-save-method "/tmp/gptel-media/")
    (setq-local org-link-file-path-type 'absolute)))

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
  :system "Format responses cleanly using Emacs Org-mode syntax. Use $...$ for
inline math without spaces inside the dollar signs, $$...$$ for display
math,and #+begin_src blocks for code.")

(gptel-make-preset 'commit
  :description "Conventional Commits message generator from Git/Magit diffs"
  :backend "Gemini"
  :model 'gemini-3.5-flash-lite
  :tools nil
  :context nil
  :temperature 0.1
  :stream t
  :system '("You write concise Git commit messages following the Conventional Commits
specification (<type>[optional scope]: <description>). Infer the most
accurate type (feat, fix, refactor, perf, style, test, docs, chore,
build, ci, revert, deps) and optional scope from the diff. Keep the
subject line imperative, lowercase, under 72 characters, and without a
trailing period. Include a brief body explaining why/key changes only
when non-obvious. Output only the commit message."))

(gptel-make-preset 'tutor
  :description "Step-by-step STEM tutor from first principles"
  :parents '(org-base)
  :backend "Gemini"
  :model 'gemini-3.5-flash
  :tools nil
  :context nil
  :temperature 0.4
  :stream t
  :system '(:append " Act as a Socratic STEM tutor. Guide me from first principles,
check my reasoning step-by-step, and do not give away the final answer
unless explicitly asked."))

(gptel-make-preset 'code-review
  :description "Audit code for security, memory safety, UB, and refactoring"
  :parents '(org-base)
  :backend "Gemini"
  :model 'gemini-4-hydrogen
  :tools nil
  :context nil
  :temperature 0.2
  :stream t
  :system '(:append " Act as a strict systems and security code reviewer. Audit
the provided code for memory and lifetime issues (leaks, dangling
 refs/pointers, UAF, double-free, RAII/ownership), UB and arithmetic
 bugs (OOB access, integer overflow, uninitialized reads,
 aliasing/alignment), security flaws (OWASP Top 10, injection, TOCTOU,
 DoS/resource exhaustion, secret/error leaks), and logic/maintainability
 issues (edge cases, correctness, clarity). List findings ordered by
 severity with exact locations and concrete fixes, then provide a clean
 refactored version in a #+begin_src block."))

(gptel-make-preset 'algo
  :description "Analyze algorithms, data structures, and asymptotic bounds"
  :parents '(org-base)
  :backend "Gemini"
  :model 'gemini-4-hydrogen
  :tools nil
  :context nil
  :temperature 0.2
  :stream t
  :system '(:append " Analyze algorithms and data structures rigorously. State
time and space complexity (best, average, worst, and amortized where
relevant), derive recurrences or invariants clearly, highlight key edge
cases, and compare trade-offs without skipping steps."))

(gptel-make-preset 'proof
  :description "Verify mathematical and CS proofs, invariants, and counterexamples"
  :parents '(org-base)
  :backend "Gemini"
  :model 'gemini-4-hydrogen
  :tools nil
  :context nil
  :temperature 0.3
  :stream t
  :system '(:append " Assist with formal reasoning, discrete mathematics, and
theoretical computer science proofs. Check definitions, quantifiers,
base cases,inductive hypotheses, and boundary conditions. Point out gaps
or subtle fallacies directly, and construct minimal counterexamples when
a claim fails."))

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
