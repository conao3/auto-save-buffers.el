;;; check-doc.el --- Run Checkdoc in batch mode -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; Check each file given as an argument and exit unsuccessfully on warnings.

;;; Code:

(require 'checkdoc)

(while command-line-args-left
  (let ((checkdoc-diagnostic-buffer " *batch Checkdoc diagnostics*")
        (file (pop command-line-args-left)))
    (with-temp-buffer
      (insert-file-contents file t)
      (goto-char (point-min))
      (emacs-lisp-mode)
      (checkdoc-current-buffer t))
    (with-current-buffer checkdoc-diagnostic-buffer
      (goto-char (point-min))
      (when (re-search-forward "^[^\n]+:[0-9]+: " nil t)
        (princ (buffer-string) 'external-debugging-output)
        (kill-emacs 1))
      (kill-buffer))))

(provide 'check-doc)

;;; check-doc.el ends here
