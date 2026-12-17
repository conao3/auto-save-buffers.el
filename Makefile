EMACS ?= emacs

ELISP_FILES := auto-save-buffers.el tests/auto-save-buffers-test.el scripts/check-doc.el

.PHONY: check
check:
	"$(EMACS)" -Q --batch -l scripts/check-doc.el $(ELISP_FILES)
	@set -eu; \
	  build=$$(mktemp -d "$${TMPDIR:-/tmp}/auto-save-buffers.XXXXXX"); \
	  trap 'rm -rf -- "$$build"' EXIT; \
	  cp $(ELISP_FILES) "$$build/"; \
	  "$(EMACS)" -Q --batch -L "$$build" \
	    --eval '(setq byte-compile-error-on-warn t)' \
	    -f batch-byte-compile "$$build/auto-save-buffers.el" \
	    "$$build/auto-save-buffers-test.el" "$$build/check-doc.el"; \
	  "$(EMACS)" -Q --batch -L "$$build" -l "$$build/auto-save-buffers-test.elc" \
	    -f ert-run-tests-batch-and-exit
