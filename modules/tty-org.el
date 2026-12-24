;;; tty-org.el --- Org-mode Module -*- lexical-binding: t -*-

;;; Commentary:

;; This module tailors settings and packages for org-mode in Emacs.

;;; Code:
;; (require 'tty-org-ref)

(require 'org)
(require 'org-protocol)
(require 'notifications)
(require-package 'org-ql)
(require 'tty-org-auto-tangle)
(require 'tty-org-bullets)
(require 'tty-org-cdlatex)
(require 'tty-org-noter)
(require 'tty-org-orgmdb)
(require 'tty-org-roam)
(require 'tty-org-toc-org)

;;* Variables:

(defconst agenda-d/ttybitnik
  (concat roam-d/ttybitnik (file-name-as-directory "agenda"))
  "Absolute name of `org-agenda' directory inside Orpheus.")

(defvar-local org-anchor-auto-id/ttybitnik nil
  "Non-nil means auto-generate CUSTOM_ID property in `org-mode' headings.
If non-nil, allow `org-anchor-update-heading/ttybitnik' to update
CUSTOM_ID properties on save or interactively.")

(defvar pomodoro--timers nil
  "List of active timer objects for `pomodoro-start/ttybitnik'.")

;;* Functions:

(defun org-capture-helper (template)
  "Expand TEMPLATE filename for `org-capture-templates'.
It returns the absolute name from local templates in
`assets-d/ttybitnik' org directory."
  (expand-file-name
   template (concat assets-d/ttybitnik (file-name-as-directory "org"))))

(defun agenda-helper (agenda-file)
  "Expand AGENDA-FILE filename for `org-capture-templates'.
It returns the absolute name from an `org-agenda' file in
`agenda-d/ttybitnik'."
  (expand-file-name agenda-file agenda-d/ttybitnik))

(defun clock-in-parent-task/bh ()
  "Move cursor to the parent (project) task if any and clock in."
  (let ((parent-task))
    (save-excursion
      (save-restriction
        (widen)
        (while (and (not parent-task) (org-up-heading-safe))
          (when (member (nth 2 (org-heading-components)) org-todo-keywords-1)
            (setq parent-task (point))))
        (if parent-task
            (org-with-point-at parent-task
              (org-clock-in)))))))

(defun clock-in-to-next/bh (kw)
  "Switch a task KW from TODO to NEXT when clocking in.
Skips capture tasks, projects, and subprojects.
Switch projects and subprojects from NEXT back to TODO"
  (when (not (and (boundp 'org-capture-mode) org-capture-mode))
    (cond
     ((and (member (org-get-todo-state) (list "TODO"))
           (is-task-p/bh))
      "NEXT")
     ((and (member (org-get-todo-state) (list "NEXT"))
           (is-project-p/bh))
      "TODO"))))

(defun is-task-p/bh ()
  "Any task with a todo keyword and no subtask."
  (save-restriction
    (widen)
    (let ((has-subtask)
          (subtree-end (save-excursion (org-end-of-subtree t)))
          (is-a-task (member (nth 2 (org-heading-components)) org-todo-keywords-1)))
      (save-excursion
        (forward-line 1)
        (while (and (not has-subtask)
                    (< (point) subtree-end)
                    (re-search-forward "^\*+ " subtree-end t))
          (when (member (org-get-todo-state) org-todo-keywords-1)
            (setq has-subtask t))))
      (and is-a-task (not has-subtask)))))

(defun is-project-p/bh ()
  "Any task with a todo keyword subtask."
  (save-restriction
    (widen)
    (let ((has-subtask)
          (subtree-end (save-excursion (org-end-of-subtree t)))
          (is-a-task (member (nth 2 (org-heading-components)) org-todo-keywords-1)))
      (save-excursion
        (forward-line 1)
        (while (and (not has-subtask)
                    (< (point) subtree-end)
                    (re-search-forward "^\*+ " subtree-end t))
          (when (member (org-get-todo-state) org-todo-keywords-1)
            (setq has-subtask t))))
      (and is-a-task has-subtask))))

(defun pomodoro--cleanup ()
  "Cancel `pomodoro--timers' and stop any running `org-timer-countdown-timer'.
Used by `pomodoro-start/ttybitnik' and `pomodoro-cancel/ttybitnik'."
  (mapc #'cancel-timer pomodoro--timers)
  (setq pomodoro--timers nil)
  (when (bound-and-true-p org-timer-countdown-timer)
    (org-timer-stop)))

(defun pomodoro-cancel/ttybitnik ()
  "Cancel a running `pomodoro-start/ttybitnik' session."
  (interactive)
  (when (or (bound-and-true-p org-timer-countdown-timer)
            pomodoro--timers)
    (pomodoro--cleanup)
    (notifications-notify :title "Pomodoro 🍅"
                          :body "Session canceled!" :urgency 'normal)
    (message "Pomodoro. Session canceled!")))

(defun pomodoro-start/ttybitnik ()
  "Start a custom pomodoro session.
This function sets up a pomodoro timer for a session duration of 50 minutes
followed by a break duration of 10 minutes.

This function displays system notifications using `notifications-notify' and
opens an `org-capture' buffer to allow pausing any active `org-clock-in' clock
during the break time.  Once the break time ends, an alarm sound is played using
`call-process-shell-command'.

The recommended workflow is to add an `org-clock-in-hook' to run this function
unless an `org-timer-countdown-timer' is already running.

Otherwise, call it interactively with \\[pomodoro-start/ttybitnik]."
  (interactive)
  (pomodoro--cleanup)
  (let* ((session-duration 50)
         (session-break 10)
         (title "Pomodoro 🍅")
         (duration-msg (format "Timer: %d minutes" session-duration))
         (break-msg (format "Break: %d minutes" session-break))
         (over-msg "Break time is up!")
         (alarm-sound "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga")
         (lock-cmd "swaylock"))
    (notifications-notify :title title :body duration-msg :urgency 'normal)
    (org-timer-set-timer session-duration)
    (message "Pomodoro. %s" duration-msg)
    (push (run-with-timer
           (+ (* session-duration 60) 1) nil
           (lambda ()
             (notifications-notify :title title :body break-msg :urgency 'critical)
             (org-timer-set-timer session-break)
             (message "Pomodoro. %s" break-msg)
             (org-capture nil "t")
             (when (bound-and-true-p org-capture-mode)
               (insert "Pomodoro break 🍅"))
             (when (executable-find lock-cmd)
               (call-process-shell-command lock-cmd nil 0))))
          pomodoro--timers)
    (push (run-with-timer
           (* (+ session-duration session-break) 60) nil
           (lambda ()
             (notifications-notify :title title :body over-msg :urgency 'normal)
             (message "Pomodoro. %s" over-msg)
             (when (file-exists-p alarm-sound)
               (call-process-shell-command
                (concat "paplay " (shell-quote-argument alarm-sound))
                nil 0))))
          pomodoro--timers)))

(defun org-agenda-binding-next/ttybitnik ()
  "Set quality of life next item movement/binding for `org-agenda'."
  (interactive)
  (org-agenda-next-item 1)
  (move-beginning-of-line 1))

(defun org-agenda-binding-previous/ttybitnik ()
  "Set quality of life previous item movement/binding for `org-agenda'."
  (interactive)
  (org-agenda-previous-item 1)
  (move-beginning-of-line 1))

(defun org-anchor--normalize-heading-to-id/ttybitnik (heading)
  "Normalize HEADING text to an anchorized ID.
Replace non-alphanumeric chars with hyphens, downcase, and trim edges."
  (let* ((lowered (downcase heading))
         (no-special (replace-regexp-in-string "[^[:alnum:]-]+" "-" lowered))
         (no-edge (replace-regexp-in-string "^-\\|-$" "" no-special)))
    no-edge))

(defun org-anchor-update-heading/ttybitnik (&optional pom)
  "Update CUSTOM_ID property for `org-mode' heading.
Only when `org-anchor-auto-id/ttybitnik' is non-nil.  When called
interactively, operate on heading at point.  When called
non-interactively, operate at POM or default to `point'."
  (interactive)
  (when (and (derived-mode-p 'org-mode)
             (bound-and-true-p org-anchor-auto-id/ttybitnik))
    (org-with-point-at (or pom (point))
      (let* ((heading (org-get-heading t t t t))
	         (id (org-anchor--normalize-heading-to-id/ttybitnik heading)))
	    (org-entry-put (or pom (point)) "CUSTOM_ID" id)
	    id))))

(defun org-anchor-update-buffer/ttybitnik ()
  "Update CUSTOM_ID property for all `org-mode' headings in current buffer.
Only when `org-anchor-auto-id/ttybitnik' is non-nil.  This function
respects buffer narrowing."
  (interactive)
  (when (and (derived-mode-p 'org-mode)
             (bound-and-true-p org-anchor-auto-id/ttybitnik))
    (org-map-entries 'org-anchor-update-heading/ttybitnik)))

(defun org-latex-preview-without-setupfile/ttybitnik (orig-fun &rest args)
  "Skip `#+SETUPFILE:' and `#+LATEX_HEADER:' lines during LaTeX previews.
Calls ORIG-FUN with ARGS."
  (let ((org-latex-header "")
        (orig-get-opts (symbol-function 'org-export--get-inbuffer-options)))
    (cl-letf (((symbol-function 'org-export--get-inbuffer-options)
               (lambda (&rest inner-args)
                 (let ((opts (apply orig-get-opts inner-args)))
                   (plist-put opts :latex-header nil)
                   opts))))
      (apply orig-fun args))))

;;* Main:

(setq org-duration-units `(("min" . 1)
			               ("h" . 60)
			               ("d" . ,(* 60 8))
			               ("w" . ,(* 60 8 5))
			               ("m" . ,(* 60 8 5 4))
			               ("y" . ,(* 60 8 5 4 10))))

(setq org-priority-start-cycle-with-default nil)
(setq org-src-preserve-indentation t)
(setq org-ellipsis " ")
(setq org-hide-emphasis-markers t)
(setq org-startup-folded 'show10levels)
(setq org-use-speed-commands t)
(setq org-src-fontify-natively t)
(setq org-src-tab-acts-natively t)
(setq org-confirm-babel-evaluate t)
(setq org-export-with-smart-quotes t)
(setq org-src-window-setup 'reorganize-frame)
(setq org-babel-python-command "python3")
(setq org-refile-targets '((nil :maxlevel . 1)
			               (org-agenda-files :maxlevel . 1)))
(setq org-agenda-files `(,(concat agenda-d/ttybitnik)))

(setq org-tag-alist '((:startgroup)
		              ("@home" . ?h)
		              ("@computer" . ?c)
		              ("@kindle" . ?k)
		              ("@cellphone" . ?r)
		              ("@office" . ?o)
		              ("@errands" . ?i)
                      (:endgroup)
		              ("@persons" . ?n)
		              (:newline)
		              (:startgrouptag)
		              ("computing" . ?C)
		              (:grouptags)
		              ("emacs" . ?e)
		              ("github" . ?g)
		              ("homelab" . ?l)
		              ("programming" . ?p)
		              ("website" . ?s)
		              (:endgrouptag)
		              (:startgrouptag)
		              ("personal" . ?P)
		              (:grouptags)
		              ("humanities" . ?u)
		              ("dreams" . ?d)
		              ("books" . ?v)
		              ("socials" . ?m)
		              ("blog" . ?b)
		              ("organizing" . ?z)
		              (:endgrouptag)
		              (:startgrouptag)
		              ("professional" . ?W)
		              (:grouptags)
		              ("translation" . ?t)
		              ("work" . ?w)
		              (:endgrouptag)
		              ("FLAGGED" . ?F)))

(setq org-capture-templates
      `(("t" "Task" entry
	     (file+headline
	      ,(agenda-helper "refile.org") "Tasks")
	     (file ,(org-capture-helper "task-template.org"))
	     :clock-in t :clock-resume t)
	    ("p" "Project" entry
	     (file+headline
	      ,(agenda-helper "refile.org") "Projects")
	     (file ,(org-capture-helper "project-template.org"))
	     :clock-in t :clock-resume t)
	    ("m" "Meeting" entry
	     (file+headline
 	      ,(agenda-helper "refile.org") "Meetings")
	     (file ,(org-capture-helper "meeting-template.org"))
	     :clock-in t :clock-resume t)
	    ("n" "Note" entry
	     (file+headline
 	      ,(agenda-helper "refile.org") "Notes")
	     (file ,(org-capture-helper "note-template.org"))
	     :clock-in t :clock-resume t)
	    ("j" "Journal" entry
	     (file+olp+datetree ,(agenda-helper "journal.org"))
	     (file ,(org-capture-helper "journal-template.org"))
	     :clock-in t :clock-resume t)))

(setq org-todo-keywords
      '((sequence "TODO(t)" "NEXT(n)" "WAIT(h@)"
		          "|" "MEET(m)" "DONE(d)" "CANCELED(c@/!)")))

(org-babel-do-load-languages 'org-babel-load-languages
			                 '((emacs-lisp . t)
			                   (shell . t)
			                   (python . t)
			                   (C . t)
			                   (plantuml . t)))

;; (setq org-agenda-window-setup 'current-window)
(setq org-agenda-start-on-weekday 0)
(setq org-agenda-show-all-dates t)
(setq org-agenda-sticky t)
(setq org-agenda-start-with-log-mode t)
;; (setq org-agenda-log-mode-items '(closed))
(setq org-agenda-persistent-filter t)
(setq org-agenda-text-search-extra-files '(agenda-archives))
(setq org-deadline-warning-days 30)
(setq org-tags-match-list-sublevels t)

(setq org-log-done 'time)
(setq org-log-into-drawer t)
(setq org-enforce-todo-dependencies t)
(setq org-agenda-dim-blocked-tasks nil)
(setq org-stuck-projects (quote ("" nil nil "")))

(org-clock-persistence-insinuate)
(add-to-list 'org-modules 'org-timer)
(setq org-timer-default-timer 50)
(setq org-clock-in-switch-to-state 'clock-in-to-next/bh)
(setq org-clock-out-remove-zero-time-clocks t)
(setq org-agenda-use-time-grid t)
(setq org-agenda-skip-additional-timestamps-same-entry t)
(setq org-clock-in-resume t)
(setq org-clock-persist t)
;; (setq org-clock-persist-query-resume nil)
(setq org-clock-report-include-clocking-task t)

(setq org-agenda-clockreport-parameter-plist
      (quote (:link t :maxlevel 5 :fileskip0 t :compact t :narrow 80)))
(setq org-agenda-clock-consistency-checks
      (quote (:max-duration "4:00"
                            :min-duration 0
                            :max-gap 0
                            :gap-ok-around ("4:00"))))

(setq org-custom-agenda/ttybitnik
      `((agenda "" ((org-agenda-span 3)))
	    (org-ql-block '(and  (todo)
			                 (children)
			                 (not (todo "WAIT" "NEXT"))
			                 (not (children (todo "NEXT"))))
		              ((org-ql-block-header "Stuck projects:")))
	    (org-ql-block '(and  (todo)
			                 (children (todo "NEXT")))
		              ((org-ql-block-header "Projects:")
		               (org-agenda-files '(,(agenda-helper "project.org")))))
	    (org-ql-block '(and (todo "NEXT")
			                (not (level 2)))
		              ((org-ql-block-header "Projects next tasks:")
		               (org-agenda-files '(,(agenda-helper "project.org")))))
	    ;; (org-ql-block '(and (todo "TODO")
	    ;; 		    (not (children))
	    ;; 		    (not (level 2)))
	    ;; 	      ((org-ql-block-header "Projects subtasks:")
	    ;; 	       (org-agenda-files '(,(agenda-helper "project.org")))))
	    (org-ql-block '(and (todo "NEXT")
			                (not (parent (todo)))
			                (not (children)))
		              ((org-ql-block-header "Next tasks:")))
	    (org-ql-block '(and (todo "TODO")
			                (not (parent (todo)))
			                (not (children)))
		              ((org-ql-block-header "Standalone tasks:")
		               (org-agenda-files '(,(agenda-helper "task.org")))))
	    (org-ql-block '(and (todo)
			                (not (todo "TODO" "NEXT")))
		              ((org-ql-block-header "Waiting and postponed tasks:")))
	    (org-ql-block '(and (parent (heading "Someday"))
			                (todo "TODO"))
		              ((org-ql-block-header "Stuck tasks (someday):")
		               (org-agenda-files '(,(agenda-helper "someday.org")))))))

(setq org-custom-agenda-gtd/ttybitnik
      `((agenda "" ((org-agenda-span 14)
		            (org-agenda-start-on-weekday nil)))
	    (org-ql-block '(and (todo "MEET")
			                (level 2))
		              ((org-ql-block-header "Meetings to refile:")
		               (org-agenda-files '(,(agenda-helper "refile.org")))))
	    (org-ql-block '(and (or (parent (heading "Projects"))
				                (parent (heading "Tasks")))
			                (level 2)
			                (children))
		              ((org-ql-block-header "Projects to refile:")
		               (org-agenda-files '(,(agenda-helper "refile.org")))))
	    (org-ql-block '(and (parent (heading "Tasks"))
			                (level 2)
			                (not (children)))
		              ((org-ql-block-header "Tasks to refile:")
		               (org-agenda-files '(,(agenda-helper "refile.org")))))
	    (org-ql-block '(and (parent (heading "Notes"))
			                (level 2))
		              ((org-ql-block-header "Notes to refile:")
		               (org-agenda-files '(,(agenda-helper "refile.org")))))
	    (org-ql-block '(and  (todo)
			                 (children)
			                 (not (todo "WAIT" "NEXT"))
			                 (not (children (todo "NEXT"))))
		              ((org-ql-block-header "Stuck projects::")))
	    (org-ql-block '(and (todo)
			                (not (todo "TODO" "NEXT")))
		              ((org-ql-block-header "Waiting and postponed tasks:")))
	    (org-ql-block '(and (parent (heading "Someday"))
			                (todo "TODO"))
		              ((org-ql-block-header "Stuck tasks (someday):")
		               (org-agenda-files '(,(agenda-helper "someday.org")))))
	    (org-ql-block '(and (done)
			                (ts :to -30))
		              ((org-ql-block-header "Tasks to archive:")))))

(setq org-custom-agenda-print/ttybitnik
      `((agenda "" ((org-agenda-span 3)))
	    (org-ql-block '(and  (todo)
			                 (children)
			                 (not (todo "WAIT" "NEXT"))
			                 (not (children (todo "NEXT"))))
		              ((org-ql-block-header "Stuck projects:")))
	    (org-ql-block '(and  (todo)
			                 (children (todo "NEXT")))
		              ((org-ql-block-header "Projects:")
		               (org-agenda-files '(,(agenda-helper "project.org")))))
	    (org-ql-block '(and (todo "NEXT")
			                (not (level 2)))
		              ((org-ql-block-header "Projects next tasks:")
		               (org-agenda-files '(,(agenda-helper "project.org")))))
	    (org-ql-block '(and (todo "NEXT")
			                (not (parent (todo)))
			                (not (children)))
		              ((org-ql-block-header "Next tasks:")))
	    (org-ql-block '(and (todo "TODO")
			                (not (parent (todo)))
			                (not (children)))
		              ((org-ql-block-header "Standalone tasks:")
		               (org-agenda-files '(,(agenda-helper "task.org")))))
	    (org-ql-block '(and (todo)
			                (not (todo "TODO" "NEXT")))
		              ((org-ql-block-header "Waiting and postponed tasks:")))))

(setq org-agenda-custom-commands
      `(("n" "Agenda for general view"
	     ,org-custom-agenda/ttybitnik)
	    ("w" "Agenda for professional context"
	     ,org-custom-agenda/ttybitnik
	     ((org-agenda-tag-filter-preset '("+professional")))
	     (nil))
	    ("p" "Agenda for personal context"
	     ,org-custom-agenda/ttybitnik
	     ((org-agenda-tag-filter-preset '("+personal")))
	     (nil))
	    ("c" "Agenda for computing context"
	     ,org-custom-agenda/ttybitnik
	     ((org-agenda-tag-filter-preset '("+computing")))
	     (nil))
	    ("g" "Agenda for organizing the week (GTD)"
	     ,org-custom-agenda-gtd/ttybitnik)
	    ("P" "Printed version of agenda"
	     ,org-custom-agenda-print/ttybitnik
	     ((org-agenda-with-colors nil)
	      (org-agenda-start-with-log-mode nil)
	      (org-agenda-current-time-string ,(car (last org-agenda-time-grid)))
          (org-agenda-fontify-priorities nil)
          (org-agenda-remove-tags t)))))

(unless config-reloaded-p/ttybitnik
  (pomodoro-start/ttybitnik))

(setq org-preview-latex-default-process 'dvisvgm)
(setq org-latex-prefer-user-labels t)
(add-to-list 'org-latex-packages-alist
             '("AUTO" "babel" t ("pdflatex" "xelatex" "lualatex")))
(add-to-list 'org-latex-packages-alist
             '("AUTO" "polyglossia" t ("xelatex" "lualatex")))
(add-to-list 'org-latex-classes
             '("tty-article"
               "\\documentclass{article}
               [NO-DEFAULT-PACKAGES]
               [NO-PACKAGES]"
               ("\\section{%s}" . "\\section*{%s}")
               ("\\subsection{%s}" . "\\subsection*{%s}")
               ("\\subsubsection{%s}" . "\\subsubsection*{%s}")
               ("\\paragraph{%s}" . "\\paragraph*{%s}")
               ("\\subparagraph{%s}" . "\\subparagraph*{%s}")))

;;* Bindings:

(define-key org-agenda-mode-map (kbd "n") 'org-agenda-binding-next/ttybitnik)
(define-key org-agenda-mode-map (kbd "p") 'org-agenda-binding-previous/ttybitnik)
(define-key org-agenda-mode-map (kbd "j") 'org-agenda-binding-next/ttybitnik)
(define-key org-agenda-mode-map (kbd "k") 'org-agenda-binding-previous/ttybitnik)

(global-set-key (kbd "C-c '") 'org-edit-src-code)
(global-set-key (kbd "C-c a") 'org-agenda)
(global-set-key (kbd "C-c c") 'org-capture)
(global-set-key (kbd "C-c l s") 'org-store-link)
(global-set-key (kbd "C-c l i") 'org-insert-link)
(global-set-key (kbd "C-c l l") 'org-insert-last-stored-link)

;; `org-cite-insert' is also bound to 'C-c C-x C-@'. From `tty-misc-citar'.
(define-key org-mode-map (kbd "C-c b i") 'org-cite-insert)

;;* Hooks:

(add-hook 'org-mode-hook 'visual-line-mode)
(add-hook 'org-mode-hook 'variable-pitch-mode)
(add-hook 'org-mode-hook 'org-indent-mode)
(add-hook 'org-mode-hook 'yas-minor-mode)

(add-hook 'org-agenda-mode-hook (lambda ()
				                  (hl-line-mode)
				                  (beacon-mode nil)))

(add-hook 'org-clock-in-hook (lambda ()
			                   (unless org-timer-countdown-timer
				                 (pomodoro-start/ttybitnik))))

(add-hook 'org-clock-out-hook 'clock-in-parent-task/bh)

(advice-add 'org-refile :after (lambda (&rest _)
				                 (org-save-all-org-buffers)))

(advice-add 'org-format-latex :around
            'org-latex-preview-without-setupfile/ttybitnik)

;;* Appearance:

;; FIXME: Find out why the right side is not rendering properly.
(defface org-link-id/ttybitnik '((t :inherit org-link
				                    :underline nil
				                    :box (:line-width -1 :style nil)))
  "Face for `org-mode' internal links (starting with id)."
  :group 'org-faces)

(org-link-set-parameters "id" :face 'org-link-id/ttybitnik)


(provide 'tty-org)

;;; tty-org.el ends here
