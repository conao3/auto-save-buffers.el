;;; auto-save-buffers.el --- Save file buffers when idle -*- lexical-binding: t; -*-

;; Author: Katsumi Yamaoka
;; Keywords: files, convenience
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; Call auto-save-buffers from an idle timer to save eligible file buffers.
;;
;; 元のコードは山岡克美氏が書いてくださった (ELF:01128)
;;
;; 使い方:
;;
;;   (require 'auto-save-buffers)
;;   (run-with-idle-timer 0.5 t 'auto-save-buffers) ; アイドル0.5秒で保存
;;
;; auto-save-buffers の on/off を切り替えるためのキー定義 (C-x a s)
;;
;;   (define-key ctl-x-map "as" 'auto-save-buffers-toggle)
;;

;;; Code:

;; 2005-01-16 02:55:33 ファイル保存時のメッセージを出さないように変更 by okuyama

;; auto-save-buffers で対象とするファイル名の正規表現
(defvar auto-save-buffers-regexp ""
  "*Regexp matching file names eligible for automatic saving.")

;; auto-save-buffers で除外するファイル名の正規表現
(defvar auto-save-buffers-exclude-regexp "^$"
  "*Regexp matching file names excluded from automatic saving.")

;;
;; あるいは auto-save-buffers の引数で正規表現を指定することもできる
;;
;; (require 'auto-save-buffers)
;; (run-with-idle-timer 0.5 t 'auto-save-buffers "\\.c$" "^$") ; .c だけ対象
;; (run-with-idle-timer 0.5 t 'auto-save-buffers ""   "\\.h$") ; .h だけ除外
;;

;; nil ならセーブしない (タイマーは回ったまま)
(defvar auto-save-buffers-active-p t
  "If non-nil, `auto-save-buffers' saves buffers.")

;; オリジナルの write-region を退避
(defalias 'original-write-region (symbol-function 'write-region)
  "Original function saved from the symbol `write-region' at load time.")

;; メッセージを出さない write-region を作成
(defun auto-save-buffers-write-region (start end filename &optional append
                                             visit lockname mustbenew)
  "Write the region from START to END to FILENAME quietly.
Pass APPEND, LOCKNAME and MUSTBENEW to `original-write-region'.
Preserve a nil or string VISIT value and suppress write messages
for other non-nil values."
  (funcall (symbol-function 'original-write-region) start end filename append
           (cond ((stringp visit) visit)
                 ((not visit) nil)
                 (t 'BeQuiet))
           lockname mustbenew))

;; 省略可能の引数で、include/exclude 用の正規表現を指定できる
(defun auto-save-buffers (&rest regexps)
  "Save modified, writable file buffers that match REGEXPS.
The first two arguments in REGEXPS are the include and exclude regexps.
A missing or nil argument uses the corresponding default variable,
`auto-save-buffers-regexp' or `auto-save-buffers-exclude-regexp'."
  (let ((include-regexp (or (car regexps) auto-save-buffers-regexp))
        (exclude-regexp (or (cadr regexps) auto-save-buffers-exclude-regexp))
        (previous-write-region (symbol-function 'write-region)))
    (unwind-protect
        (save-excursion
          (fset 'write-region (symbol-function 'auto-save-buffers-write-region))
          (dolist (buffer (buffer-list))
            (when (buffer-live-p buffer)
              (with-current-buffer buffer
                (when (and buffer-file-name
                           auto-save-buffers-active-p
                           (buffer-modified-p)
                           (not buffer-read-only)
                           (string-match include-regexp buffer-file-name)
                           (not (string-match exclude-regexp buffer-file-name))
                           (not (buffer-base-buffer)) ;; 基底バッファのみ保存
                           (file-writable-p buffer-file-name))
                  (basic-save-buffer)
                  (set-visited-file-modtime)
                  (set-buffer-modified-p nil))))))
      (fset 'write-region previous-write-region))))

;; auto-save-buffers の on/off をトグルで切り替える
;; Based on the code by Yoshihiro (いやな日記 2004-03-23)
(defun auto-save-buffers-toggle ()
  "Toggle whether automatic buffer saving is active."
  (interactive)
  (if auto-save-buffers-active-p
      (setq auto-save-buffers-active-p nil)
    (setq auto-save-buffers-active-p t))
  (if auto-save-buffers-active-p
      (message "auto-save-buffers on")
    (message "auto-save-buffers off")))

;;
;; Emacs 21 以降で Makefile の編集時に "Suspicious line XXX. Save anyway"
;; というプロンプトを出さないようにするためのおまじない
;;
(add-hook 'makefile-mode-hook
          (function (lambda ()
                      (fset 'makefile-warn-suspicious-lines 'ignore))))

(provide 'auto-save-buffers)

;;; auto-save-buffers.el ends here
