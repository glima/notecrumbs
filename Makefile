# Shortcuts for the cargo commands this project uses. `make help` lists them.
#
# ARGS is passed on: to cargo by the build, check and test targets, and to
# notecrumbs itself by the run targets.
#
#   make test ARGS=permalink
#   make run ARGS='--mode personal --npub npub1...'
#   NOTECRUMBS_NPUB=npub1... make run-owner-only

name := notecrumbs

CARGO ?= cargo
ARGS ?=

# Installation paths. DESTDIR stages the install for packaging.

prefix ?= /usr/local
bindir ?= $(prefix)/bin
cargo-target-dir := $(or $(CARGO_TARGET_DIR),target)
bin-dst := $(DESTDIR)$(bindir)/$(name)

# Where the personal-mode targets listen. It is also the origin their pages
# link to, so that links lead back to the local server.
bind ?= 127.0.0.1:3000

# The owner comes from the environment, where notecrumbs reads it itself.
require-npub = @test -n "$$NOTECRUMBS_NPUB" || { \
	echo "$@: set NOTECRUMBS_NPUB to the owner's npub or hex pubkey:" >&2; \
	echo "  NOTECRUMBS_NPUB=npub1... make $@" >&2; \
	exit 1; }

run-personal-mode = env RUST_BACKTRACE=full $(CARGO) run --release -- \
	--mode personal --bind $(bind) --base-url http://$(bind)

.DEFAULT_GOAL := build-release

.PHONY: help clean build-debug build-release check fmt test test-verbose \
	run run-debug run-personal run-owner-only install install-debug uninstall

help: ## Lists the targets
	@awk -F ':.*## ' '/^[a-z-]+:.*## / { printf "  %-15s %s\n", $$1, $$2 }' $(MAKEFILE_LIST)

clean: ## `cargo clean`, which also removes the test databases in target/test-dbs
	$(CARGO) clean

build-debug: ## Compiles with debug profile
	$(CARGO) build $(ARGS)

build-release: ## Compiles with release profile (the default target)
	$(CARGO) build --release $(ARGS)

# Clippy runs without --all-targets, so it leaves the tests uncompiled.
# Building them here catches a change that breaks them without running them;
# the whole pre-PR checklist is `make check test`.
check: ## Runs a formatting check and a clippy check, and compiles the tests
	@echo "Checking formatting..."
	$(CARGO) fmt --check
	$(CARGO) clippy $(ARGS) -- -D warnings
	@echo "Checking that tests compile..."
	$(CARGO) test --no-run $(ARGS)

fmt: ## Reformats the code (fixes what the formatting check reports)
	$(CARGO) fmt

# Plain `cargo test`, as CI runs it, even where cargo-nextest is installed:
# nextest gives every test its own process, and a gate should run the tests
# the way CI does.
test: ## Runs the tests (one module: make test ARGS=permalink)
	$(CARGO) test $(ARGS)

test-verbose: ## Runs the tests with their output shown
	$(CARGO) test $(ARGS) -- --nocapture

run: ## Runs the release build, with ARGS as its flags
	env RUST_BACKTRACE=full $(CARGO) run --release -- $(ARGS)

run-debug: ## Runs the debug build, with ARGS as its flags
	env RUST_BACKTRACE=full $(CARGO) run -- $(ARGS)

# Both sync from relays into nostrdb in NOTECRUMBS_DB_DIR (this directory if
# unset) and serve at http://$(bind). ARGS adds flags; another port is
# `make run-personal bind=127.0.0.1:8080`.
run-personal: ## Runs NOTECRUMBS_NPUB's site locally: their posts and all that sync stored
	$(require-npub)
	$(run-personal-mode) $(ARGS)

run-owner-only: ## Runs NOTECRUMBS_NPUB's site locally with --owner-only: their posts alone
	$(require-npub)
	$(run-personal-mode) --owner-only $(ARGS)

# The install targets don't build, so they can run under sudo without cargo.
# Fonts and images are compiled into the binary; it is all there is to install.
install: ## Installs the release build (after `make`)
	install -Dm0755 $(cargo-target-dir)/release/$(name) $(bin-dst)

install-debug: ## Installs the debug build (after `make build-debug`)
	install -Dm0755 $(cargo-target-dir)/debug/$(name) $(bin-dst)

uninstall: ## Removes the installed binary
	rm -f $(bin-dst)
