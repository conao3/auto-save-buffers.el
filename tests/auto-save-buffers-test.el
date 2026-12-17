;;; auto-save-buffers-test.el --- Test automatic buffer saving -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; Exercise buffer selection and saving with isolated temporary files.

;;; Code:

(require 'auto-save-buffers)
(require 'cl-lib)
(require 'ert)

(defun auto-save-buffers-test--buffer (directory name)
  "Open a modified buffer for the file NAME in DIRECTORY."
  (let ((buffer (find-file-noselect (expand-file-name name directory))))
    (with-current-buffer buffer
      (insert "unsaved text\n"))
    buffer))

(defmacro auto-save-buffers-test--with-files (&rest body)
  "Run BODY with fresh buffers whose files live in a temporary directory."
  (declare (indent 0) (debug t))
  `(let* ((directory (make-temp-file "auto-save-buffers-test-" t))
            (eligible (auto-save-buffers-test--buffer directory "eligible.txt"))
            (excluded (auto-save-buffers-test--buffer directory "excluded.txt"))
            (other (auto-save-buffers-test--buffer directory "other.md"))
            (auto-save-buffers-regexp "")
            (auto-save-buffers-exclude-regexp "^$")
            (auto-save-buffers-active-p t))
       (unwind-protect
           (progn ,@body)
         (dolist (buffer (list eligible excluded other))
           (when (buffer-live-p buffer)
             (with-current-buffer buffer
               (set-buffer-modified-p nil)
               (kill-buffer buffer))))
         (delete-directory directory t))))

(defun auto-save-buffers-test--saved-p (buffer)
  "Return non-nil if BUFFER visited a file saved with the fixture text."
  (let ((file (buffer-local-value 'buffer-file-name buffer)))
    (and (file-exists-p file)
         (with-temp-buffer
           (insert-file-contents file)
           (equal (buffer-string) "unsaved text\n"))
         (not (buffer-modified-p buffer))
         (verify-visited-file-modtime buffer))))

(ert-deftest auto-save-buffers-test-selection ()
  (auto-save-buffers-test--with-files
    (auto-save-buffers "\\.txt\\'" "excluded")
    (should (auto-save-buffers-test--saved-p eligible))
    (should (buffer-modified-p excluded))
    (should (buffer-modified-p other))
    (should-not (file-exists-p (buffer-local-value 'buffer-file-name excluded)))
    (should-not (file-exists-p (buffer-local-value 'buffer-file-name other)))))

(ert-deftest auto-save-buffers-test-defaults-and-toggle ()
  (auto-save-buffers-test--with-files
    (let ((auto-save-buffers-regexp "\\.txt\\'")
          (auto-save-buffers-exclude-regexp "excluded"))
      (auto-save-buffers-toggle)
      (should-not auto-save-buffers-active-p)
      (auto-save-buffers)
      (should (buffer-modified-p eligible))
      (auto-save-buffers-toggle)
      (should auto-save-buffers-active-p)
      (auto-save-buffers nil nil)
      (should (auto-save-buffers-test--saved-p eligible))
      (should (buffer-modified-p excluded))
      (should (buffer-modified-p other)))))

(ert-deftest auto-save-buffers-test-skip-ineligible-buffers ()
  (auto-save-buffers-test--with-files
    (with-current-buffer excluded
      (setq buffer-read-only t))
    (with-current-buffer other
      (set-buffer-modified-p nil))
    (with-temp-buffer
      (insert "not visiting a file")
      (auto-save-buffers)
      (should (buffer-modified-p)))
    (should (auto-save-buffers-test--saved-p eligible))
    (should (buffer-modified-p excluded))
    (should-not (file-exists-p (buffer-local-value 'buffer-file-name excluded)))
    (should-not (file-exists-p (buffer-local-value 'buffer-file-name other)))))

(ert-deftest auto-save-buffers-test-restore-buffer-and-point ()
  (auto-save-buffers-test--with-files
    (with-current-buffer eligible
      (goto-char (point-max))
      (add-hook 'after-save-hook (lambda () (goto-char (point-min))) nil t)
      (auto-save-buffers "eligible")
      (should (eq (current-buffer) eligible))
      (should (= (point) (point-max))))))

(ert-deftest auto-save-buffers-test-dead-snapshot-buffer ()
  (auto-save-buffers-test--with-files
    (let ((snapshot (list eligible excluded other))
          (auto-save-buffers-regexp "eligible"))
      (with-current-buffer eligible
        (add-hook 'after-save-hook
                  (lambda ()
                    (with-current-buffer excluded
                      (set-buffer-modified-p nil)
                      (kill-buffer excluded)))
                  nil t))
      (cl-letf (((symbol-function 'buffer-list) (lambda (&rest _) snapshot)))
        (auto-save-buffers))
      (should-not (buffer-live-p excluded))
      (should (auto-save-buffers-test--saved-p eligible)))))

(ert-deftest auto-save-buffers-test-preserve-writer-on-error ()
  (auto-save-buffers-test--with-files
    (let ((writer (lambda (&rest _) (error "Unexpected direct write"))))
      (cl-letf (((symbol-function 'write-region) writer)
                ((symbol-function 'basic-save-buffer)
                 (lambda (&rest _) (error "Synthetic save failure"))))
        (should-error (auto-save-buffers "eligible"))
        (should (eq writer (symbol-function 'write-region))))
      (should (buffer-modified-p eligible))
      (should-not (file-exists-p (buffer-local-value 'buffer-file-name eligible))))))

(ert-deftest auto-save-buffers-test-quiet-visit-semantics ()
  (cl-letf (((symbol-function 'original-write-region) (lambda (&rest args) args)))
    (dolist (case '((nil . nil) (t . BeQuiet) ("visited" . "visited")
                    (quiet . BeQuiet)))
      (should (equal (auto-save-buffers-write-region
                      1 2 "destination" t (car case) "lock" 'excl)
                     (list 1 2 "destination" t (cdr case) "lock" 'excl))))))

(ert-deftest auto-save-buffers-test-makefile-hook ()
  (require 'make-mode)
  (cl-letf (((symbol-function 'makefile-warn-suspicious-lines)
             (lambda () (error "Synthetic warning"))))
    (with-temp-buffer
      (makefile-mode)
      (should (eq (symbol-function 'makefile-warn-suspicious-lines) 'ignore)))))

(provide 'auto-save-buffers-test)

;;; auto-save-buffers-test.el ends here
