;;; tty-org-roam.el --- Org-mode Roam Research -*- lexical-binding: t -*-

;;; Commentary:

;; Org-roam related tunings.

;; Docs:
;;  <https://github.com/org-roam/org-roam-bibtex/blob/main/doc/orb-manual.org>

;;; Code:

(require-package 'org-roam)
(require-package 'org-roam-bibtex)
(require-package 'org-roam-ui)

;;* Variables:

(defconst roam-d/ttybitnik
  (concat orpheusmx-d/ttybitnik (file-name-as-directory "org-roam"))
  "Absolute name of org-roam directory inside Orpheus.")

(defconst org-roam-video--user-agent
  (concat "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
          "AppleWebKit/537.36 (KHTML, like Gecko) "
          "Chrome/120.0.0.0 Safari/537.36")
  "User-Agent header for `org-roam-video-capture/ttybitnik'.")

;;* Functions:

(defun roam-capture-helper (template)
  "Expand TEMPLATE filename for `org-roam-capture-templates'.
It returns the absolute name from local templates in
`assets-d/ttybitnik' org-roam directory."
  (expand-file-name
   template (concat assets-d/ttybitnik (file-name-as-directory "org-roam"))))

(defun org-roam-video--gethash (key table)
  "Safely fetch KEY from TABLE if TABLE is a valid hash-table.
Used by 'org-roam-video-capture/ttybitnik'."
  (when (hash-table-p table)
    (gethash key table)))

(defun org-roam-video--fetch-json (url &optional json-file socket-timeout)
  "Fetch metadata JSON hash-table for URL or read from JSON-FILE.
Used by 'org-roam-video-capture/ttybitnik'. SOCKET-TIMEOUT defaults to
20 seconds."
  (message "Fetching metadata for %s..." (or json-file url))
  (with-temp-buffer
    (if json-file
        (insert-file-contents json-file)
      (let ((exit-code (call-process
                        "yt-dlp" nil '(t nil) nil
                        "--no-warnings"
                        "--dump-json"
                        "--socket-timeout" (number-to-string (or socket-timeout 20))
                        "--sub-langs" "en"
                        "--" url)))
        (unless (zerop exit-code)
          (error "Fetching failed with exit code %d" exit-code))))
    (goto-char (point-min))
    (json-parse-buffer :object-type 'hash-table
                       :array-type 'list
                       :null-object nil
                       :false-object nil)))

(defun org-roam-video--fetch-transcript (json)
  "Fetch and clean the English transcript from metadata JSON hash-table.
Used by 'org-roam-video-capture/ttybitnik'."
  (when-let* ((subs (org-roam-video--gethash "requested_subtitles" json))
              (sub-en (org-roam-video--gethash "en" subs))
              (sub-url (and (hash-table-p sub-en)
                            (org-roam-video--gethash "url" sub-en)))
              (raw-text (with-temp-buffer
                          (when (zerop (call-process
                                        "curl" nil t nil
                                        "-sL" "--fail" "--compressed"
                                        "--proto" "=https"
                                        "--proto-redir" "=https,http"
                                        "--max-filesize" "10485760"
                                        "--max-time" "30"
                                        "--user-agent" org-roam-video--user-agent
                                        "--" sub-url))
                            (buffer-string))))
              ((not (string-empty-p (string-trim raw-text))))
              ((not (string-match-p "<html" (downcase raw-text)))))
    (let* ((stripped  (replace-regexp-in-string
                       "^[0-9]+$\\|^.*-->.*$\\|^WEBVTT.*$\\|^NOTE.*$"
                       "" raw-text))
           (flattened (replace-regexp-in-string "[ \t\n\r]+" " " stripped)))
      (string-trim flattened))))

(defun org-roam-video--extract-metadata (json &optional include-transcript)
  "Extract capture metadata from JSON hash table.
Used by `org-roam-video-capture/ttybitnik'.  If INCLUDE-TRANSCRIPT is
non-nil, fetch and clean the transcript.  Returns a property list with
keywords `:channel', `:title', `:chapters', and `:transcript'."
  (let ((channel  (or (org-roam-video--gethash "uploader" json) ""))
        (title    (or (org-roam-video--gethash "title" json) ""))
        (chapters (when-let* ((chapter-list (org-roam-video--gethash "chapters" json)))
                    (mapconcat
                     (lambda (chapter)
                       (format "- %s" (or (org-roam-video--gethash "title" chapter) "")))
                     chapter-list "\n")))
        (transcript (when include-transcript
                      (org-roam-video--fetch-transcript json))))
    (list :channel    channel
          :title      title
          :chapters   chapters
          :transcript transcript)))

(defun org-roam-video-capture/ttybitnik (&optional json-file socket-timeout)
  "Capture a video into an `org-roam' node with auto-fetched metadata.
If JSON-FILE is non-nil, read metadata from that file instead.
SOCKET-TIMEOUT is the fetching timeout in seconds, defaulting to 20.
Interactively, a prefix argument prompts for JSON-FILE."
  (interactive (list (when current-prefix-arg
                       (read-file-name "JSON file (debug): " nil nil t))
                     nil))
  (let* ((url             (read-string "Video URL: "))
         (json            (org-roam-video--fetch-json url json-file socket-timeout))
         (channel         (or (org-roam-video--gethash "uploader" json) ""))
         (title           (or (org-roam-video--gethash "title" json) ""))
         (possessive      (if (string-suffix-p "s" channel t) "'" "'s"))
         (title-default   (format "%s%s %s" channel possessive title))
         (title-confirmed (read-string "Title: " title-default))
         (slug            (org-roam-node-slugify title-confirmed))
         (incl-transcript (y-or-n-p "Include transcription? "))
         (meta            (org-roam-video--extract-metadata json incl-transcript)))
    (org-roam-capture- :node (org-roam-node-create :title title-confirmed)
                       :templates org-roam-capture-templates
                       :keys "cv"
                       :info `(:url ,url
                                    :slug ,slug
                                    :chapters ,(plist-get meta :chapters)
                                    :transcript ,(plist-get meta :transcript)))))

;;* Main:
;; (setq orb-insert-interface 'helm-bibtex)

(setq org-roam-directory (file-truename roam-d/ttybitnik))
(setq org-roam-mode-sections (list #'org-roam-backlinks-section
				                   #'org-roam-reflinks-section
				                   #'org-roam-unlinked-references-section))

(setq org-roam-capture-templates
      `(("p" "Project")
	    ("pw" "Writing" plain
	     (file ,(roam-capture-helper "writing-template.org"))
	     :target (file "%<%Y%m%d%H%M%S>-writing-${slug}.org")
	     :unnarrowed t :clock-in t :clock-resume t
	     :jump-to-captured t :kill-buffer nil)

	    ("pp" "Presenting" plain
	     (file ,(roam-capture-helper "presenting-template.org"))
	     :target (file "%<%Y%m%d%H%M%S>-presenting-${slug}.org")
	     :unnarrowed t :clock-in t :clock-resume t
	     :jump-to-captured t :kill-buffer nil)

	    ("pb" "Blogging" plain
	     (file ,(roam-capture-helper "blogging-template.org"))
	     :target (file "%<%Y%m%d%H%M%S>-blogging-${slug}.org")
	     :unnarrowed t :clock-in t :clock-resume t
	     :jump-to-captured t :kill-buffer nil)

	    ("ps" "Sprint" plain
	     (file ,(roam-capture-helper "sprint-template.org"))
	     :target (file "%<%Y%m%d%H%M%S>-sprint-${slug}.org")
	     :unnarrowed t :clock-in t :clock-resume t)

	    ("c" "Capture")
	    ("cb" "Book" plain
	     (file ,(roam-capture-helper "book-template.org"))
	     :target (file "ref/${citekey}.org")
	     :unnarrowed t :clock-in t :clock-resume t)

	    ("cm" "Movie" plain
	     (file ,(roam-capture-helper "movie-template.org"))
	     :target (file "%<%Y%m%d%H%M%S>-movie-${slug}.org")
	     :unnarrowed t :clock-in t :clock-resume t)

	    ("cu" "Music" plain
	     (file ,(roam-capture-helper "music-template.org"))
	     :target (file "%<%Y%m%d%H%M%S>-music-${slug}.org")
	     :unnarrowed t :clock-in t :clock-resume t)

	    ("cr" "Person" plain
	     (file ,(roam-capture-helper "person-template.org"))
	     :target (file "%<%Y%m%d%H%M%S>-person-${slug}.org")
	     :unnarrowed t :clock-in t :clock-resume t)

	    ("cp" "Podcast" plain
	     (file ,(roam-capture-helper "podcast-template.org"))
	     :target (file "%<%Y%m%d%H%M%S>-podcast-${slug}.org")
	     :unnarrowed t :clock-in t :clock-resume t)

	    ("co" "Poem" plain
	     (file ,(roam-capture-helper "poem-template.org"))
	     :target (file "%<%Y%m%d%H%M%S>-poem-${slug}.org")
	     :unnarrowed t :clock-in t :clock-resume t)

	    ("cq" "Quote" plain
	     (file ,(roam-capture-helper "quote-template.org"))
	     :target (file "%<%Y%m%d%H%M%S>-quote-${slug}.org")
	     :unnarrowed t :clock-in t :clock-resume t)

	    ("ct" "Text" plain
	     (file ,(roam-capture-helper "text-template.org"))
	     :target (file "%<%Y%m%d%H%M%S>-text-${slug}.org")
	     :unnarrowed t :clock-in t :clock-resume t)

	    ("ch" "Theatre" plain
	     (file ,(roam-capture-helper "theatre-template.org"))
	     :target (file "%<%Y%m%d%H%M%S>-theatre-${slug}.org")
	     :unnarrowed t :clock-in t :clock-resume t)

	    ("cv" "Video" plain
	     (file ,(roam-capture-helper "video-template.org"))
	     :target (file "%<%Y%m%d%H%M%S>-video-${slug}.org")
	     :unnarrowed t :clock-in t :clock-resume t)

	    ("n" "Note")
	    ("nc" "Class" plain
	     (file ,(roam-capture-helper "class-template.org"))
	     :target (file "%<%Y%m%d%H%M%S>-class-${slug}.org")
	     :unnarrowed t :clock-in t :clock-resume t)

	    ("no" "Convo" plain
	     (file ,(roam-capture-helper "convo-template.org"))
	     :target (fiLe "%<%Y%m%d%H%M%S>-convo-${slug}.org")
	     :unnarrowed t :clock-in t :clock-resume t)

	    ("nu" "Course" plain
	     (file ,(roam-capture-helper "course-template.org"))
	     :target (file "%<%Y%m%d%H%M%S>-course-${slug}.org")
	     :unnarrowed t :clock-in t :clock-resume t)

	    ("ni" "Idea" plain
	     (file ,(roam-capture-helper "idea-template.org"))
	     :target (file "%<%Y%m%d%H%M%S>-idea-${slug}.org")
	     :unnarrowed t :clock-in t :clock-resume t)

	    ("nz" "Zettel" plain
	     (file ,(roam-capture-helper "zettel-template.org"))
	     :target (file "%<%Y%m%d%H%M%S>-zettel-${slug}.org")
	     :unnarrowed t :clock-in t :clock-resume t)

	    ("i" "Index" plain
	     (file ,(roam-capture-helper "index-template.org"))
	     :target (file "%<%Y%m%d%H%M%S>-index-${slug}.org")
	     :unnarrowed t :clock-in t :clock-resume t)))

(setq orb-roam-ref-format 'org-cite)
(setq orb-autokey-format "%A%y")
(setq orb-process-file-keyword t)
(setq orb-attached-file-extensions '("pdf" "epub" "mobi"))
;; Manually enter each field used for expansion.
(setq orb-preformat-keywords
      '("citekey" "entry-type" "date" "pdf?" "note?" "file" "author" "editor"
        "author-abbrev" "editor-abbrev" "author-or-editor-abbrev"
        ;; Custom. Above are defaults.
        "title" "url" "custom_type" "keywords"))

(setq org-roam-ui-sync-theme t)
(setq org-roam-ui-follow t)
(setq org-roam-ui-update-on-save t)
(setq org-roam-ui-open-on-start t)
(setq org-roam-node-display-template "${title:*} ${tags:30}")

(org-roam-db-autosync-mode 1)

(org-roam-bibtex-mode 1)

;;* Bindings:

(global-set-key (kbd "C-c n f") 'org-roam-node-find)
(global-set-key (kbd "C-c n i") 'org-roam-node-insert)
(global-set-key (kbd "C-c n r") 'org-roam-ref-add)
(global-set-key (kbd "C-c n t") 'org-roam-tag-add)
(global-set-key (kbd "C-c n c") 'org-roam-capture)
(global-set-key (kbd "C-c n n") 'org-roam-buffer-toggle)
(global-set-key (kbd "C-c n a") 'org-roam-alias-add)
(global-set-key (kbd "C-c n s") 'org-roam-db-sync)
(global-set-key (kbd "C-c n u") 'org-roam-ui-mode)
(global-set-key (kbd "C-c n y") 'org-roam-ui-sync-theme)

(global-set-key (kbd "C-c b c") 'orb-insert-link)

;;* Hooks:

(add-hook 'kill-emacs-hook 'org-roam-db-sync)

;;* Appearance:

(add-to-list 'display-buffer-alist
	         '("\\*org-roam\\*"
	           (display-buffer-in-direction)
	           (direction . right)
	           (window-width . 0.33)
	           (window-height . fit-window-to-buffer)))

(provide 'tty-org-roam)

;;; tty-org-roam.el ends here
