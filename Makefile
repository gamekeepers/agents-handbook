# ==============================================================================
# Agents Handbook — Makefile
# ==============================================================================
# Usage:  make <target>

.PHONY: install serve build deploy clean help

install:            ## Install docs toolchain into the active environment
	pip install -r requirements.txt

serve:              ## Live-preview at http://127.0.0.1:8000 (auto-reloads)
	mkdocs serve

build:              ## Build the static site into ./site (strict = fail on warnings)
	mkdocs build --strict

deploy:             ## Manual publish to GitHub Pages (CI does this on push to main)
	mkdocs gh-deploy --force

clean:
	rm -rf site

help:
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | \
	  awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-10s\033[0m %s\n", $$1, $$2}'
