# Convenience targets for Rayfield Gen2.
# Requires GNU Make plus the Rokit-managed tools listed in rokit.toml.

.DEFAULT_GOAL := help

ROKIT ?= rokit
ROJO ?= rojo
LUNE ?= lune
STYLUA ?= stylua
SELENE ?= selene
LUAU_LSP ?= luau-lsp
CURL ?= curl
GIT ?= git
ifeq ($(OS),Windows_NT)
MKDIR ?= powershell -NoProfile -Command "& { param($$p) New-Item -ItemType Directory -Force -Path $$p | Out-Null }"
else
MKDIR ?= mkdir -p
endif
HOOKS_DIR ?= .githooks

SRC_DIR ?= src
TESTS_DIR ?= tests
EXAMPLE_FILE ?= example.client.luau
TEST_SPECS_DIR ?= tests/components tests/integration tests/runner tests/utility
SCRIPTS_DIR ?= scripts
PROJECT_FILE ?= default.project.json
TEST_PROJECT_FILE ?= test.project.json
WAX_PROJECT ?= wax.project.json
PLACE_FILE ?= Rayfield Gen2.rbxlx
TEST_PLACE_FILE ?= Rayfield Gen2 Tests.rbxlx
BUNDLE_FILE ?= build/bundled.luau
TESTEZ_MODEL ?= build/TestEZ.rbxm
TESTEZ_MODEL_URL ?= https://github.com/Roblox/testez/releases/download/v0.3.2/TestEZ.rbxm
SOURCEMAP ?= sourcemap.json
GLOBAL_TYPES ?= globalTypes.d.luau
# pinned so a luau-lsp push cant change what typecheck means. bump it deliberately.
LUAU_LSP_REF ?= e27c8b37024818c0a3d60f341ae0aba87e6d58d1
GLOBAL_TYPES_URL ?= https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/$(LUAU_LSP_REF)/scripts/globalTypes.d.luau
# records which ref the local defs came from, so bumping the pin refreshes them
GLOBAL_TYPES_STAMP ?= $(GLOBAL_TYPES).ref
COVERAGE_THRESHOLD ?= 70

.PHONY: help install hooks ci check verify worker-test release preview test test-verbose coverage coverage-baseline testez-model test-place format format-check lint typecheck build bundle serve sourcemap-watch dev clean

help:
	@echo Rayfield Gen2 Make targets:
	@echo   install    Trust and install Rokit tools
	@echo   hooks      Configure Git to use repository hooks
	@echo   ci         Run the required format, lint, typecheck, test, and coverage gate
	@echo   check      Alias for the required CI gate
	@echo   verify     Run the CI gate and the loader Worker tests
	@echo   worker-test  Run the loader Worker tests, Node 24 or later
	@echo   release    Publish version.txt from origin/main, with optional DRY_RUN=1 or FORCE=1
	@echo   preview    Publish the rolling preview from origin/dev, with optional DRY_RUN=1
	@echo   test       Run unit tests and enforce coverage for CI/local validation
	@echo   test-verbose  Run unit tests with Rayfield logs enabled
	@echo   coverage   Run tests and write coverage reports
	@echo   coverage-baseline Refresh coverage-baseline.json from current coverage
	@echo   testez-model Download the TestEZ model used by Studio tests
	@echo   test-place Build the Roblox Studio test place
	@echo   format     Format Luau source with StyLua
	@echo   format-check Check Luau source formatting with StyLua
	@echo   lint       Lint Luau source with Selene
	@echo   typecheck  Generate sourcemap and run luau-lsp analysis
	@echo   build      Build the Rojo place file
	@echo   bundle     Build the release Luau bundle
	@echo   serve      Start the Rojo development server
	@echo   clean      Remove generated local outputs
	@echo   dev        Start Rojo serve and watch sourcemap generation

install:
	$(ROKIT) trust rojo-rbx/rojo
	$(ROKIT) trust lune-org/lune
	$(ROKIT) trust seaofvoices/darklua
	$(ROKIT) trust JohnnyMorganz/StyLua
	$(ROKIT) trust Kampfkarren/selene
	$(ROKIT) trust JohnnyMorganz/luau-lsp
	$(ROKIT) install

hooks:
	$(GIT) config --local core.hooksPath $(HOOKS_DIR)

ci: check

check: format-check lint typecheck test
	@echo all checks passed

verify: ci worker-test

worker-test:
	node --test "worker/test/*.test.ts"

release:
	scripts/publish.sh release $(if $(DRY_RUN),--dry-run) $(if $(FORCE),--force)

preview:
	scripts/publish.sh preview $(if $(DRY_RUN),--dry-run)

test:
	$(LUNE) run scripts/run-tests.luau -- --coverage-threshold=$(COVERAGE_THRESHOLD)

test-verbose:
	$(LUNE) run scripts/run-tests.luau -- --coverage-threshold=$(COVERAGE_THRESHOLD) --verbose-logs

coverage: test
	@echo coverage reports written to coverage/coverage.txt and coverage/coverage-summary.json

coverage-baseline:
	$(LUNE) run scripts/run-tests.luau -- --coverage-threshold=$(COVERAGE_THRESHOLD) --update-coverage-baseline
	@echo coverage baseline written to coverage-baseline.json

testez-model: $(TESTEZ_MODEL)

test-place: $(TESTEZ_MODEL)
	$(ROJO) build $(TEST_PROJECT_FILE) -o "$(TEST_PLACE_FILE)"

$(TESTEZ_MODEL):
	$(MKDIR) "$(dir $(TESTEZ_MODEL))"
	$(CURL) -fsSL -o "$(TESTEZ_MODEL)" "$(TESTEZ_MODEL_URL)"

format:
	$(STYLUA) --syntax Luau $(SRC_DIR) $(TESTS_DIR) $(SCRIPTS_DIR) $(EXAMPLE_FILE)

format-check:
	$(STYLUA) --syntax Luau --check $(SRC_DIR) $(TESTS_DIR) $(SCRIPTS_DIR) $(EXAMPLE_FILE)

lint:
	$(SELENE) generate-roblox-std
	$(SELENE) $(SRC_DIR) $(TESTS_DIR) $(EXAMPLE_FILE)

# a stale stamp makes the defs phony so they redownload, not just when the file is missing
ifneq ($(strip $(file <$(GLOBAL_TYPES_STAMP))),$(LUAU_LSP_REF))
.PHONY: $(GLOBAL_TYPES)
endif

$(GLOBAL_TYPES):
	$(CURL) -fsSL -o "$(GLOBAL_TYPES)" "$(GLOBAL_TYPES_URL)"
	echo $(LUAU_LSP_REF) > "$(GLOBAL_TYPES_STAMP)"

typecheck: $(GLOBAL_TYPES)
	$(ROJO) sourcemap $(PROJECT_FILE) -o $(SOURCEMAP)
	$(LUAU_LSP) analyze --sourcemap=$(SOURCEMAP) --defs=$(GLOBAL_TYPES) --no-strict-dm-types $(SRC_DIR) $(TEST_SPECS_DIR) $(EXAMPLE_FILE)

build:
	$(ROJO) build $(PROJECT_FILE) -o "$(PLACE_FILE)"

# minified: the bundle is fetched over HttpGet on every run, and unminified is 2.3x the size.
# wax only emits line offsets when it isn't minifying, so a crash report carries a traceback
# naming the functions but not source lines.
bundle:
	$(MKDIR) "$(dir $(BUNDLE_FILE))"
	$(LUNE) run wax bundle output="$(BUNDLE_FILE)" input="$(WAX_PROJECT)" minify=true env-name=Rayfield

serve:
	$(ROJO) serve $(PROJECT_FILE)

sourcemap-watch:
	$(ROJO) sourcemap $(PROJECT_FILE) -o $(SOURCEMAP) --watch

dev:
	$(MAKE) -j2 sourcemap-watch serve

clean:
	$(GIT) clean -fdX -- build coverage $(SOURCEMAP) roblox.yml $(GLOBAL_TYPES) $(GLOBAL_TYPES_STAMP) "$(PLACE_FILE)" "$(TEST_PLACE_FILE)"
