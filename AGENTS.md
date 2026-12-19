# JASP Module

ALWAYS follow these instructions first and fallback to additional search and context gathering ONLY if the information in these instructions is incomplete or found to be in error.

This is a JASP module. It contains QML user-facing interfaces and R backend computations.

In all interactions and commit messages, be extremely concise and sacrifice grammar for the sake of concision.

## Detailed Instructions

For comprehensive guidance on specific topics, read the corresponding rule file **before working on matching file types** (Claude Code loads the same rules from `.claude/rules/` by itself when it opens such a file):

- **[Module Architecture](.agents/rules/jasp-module-architecture.md)** - **Start here.** QML-Desktop-R reactive loop, jaspResults persistence, options mapping, data flow. Read when working on `R/*.R`, `inst/qml/*.qml`, or `tests/testthat/*.R`.
- **[Dependency Management](.agents/rules/jasp-dependency-management.md)** - $dependOn mechanics, inheritance, vectors, per-value deps, sentinel pattern. Read when working on `R/*.R`.
- **[State Management](.agents/rules/jasp-state-management.md)** - createJaspState caching, model fit patterns, metadata state, dynamic containers. Read when working on `R/*.R`.
- **[R Backend Development](.agents/rules/r-instructions.md)** - R function structure, validation, style conventions. Read when working on `R/*.R`.
- **[Tables](.agents/rules/jasp-tables.md)** - Table lifecycle, columns, rows, footnotes, error display. Read when working on `R/*.R`.
- **[Plots](.agents/rules/jasp-plots.md)** - Plot lifecycle, composite plots, subgroup/facet patterns. Read when working on `R/*.R`.
- **[Containers & Errors](.agents/rules/jasp-containers-and-errors.md)** - Container patterns, HTML output, error handling. Read when working on `R/*.R`.
- **[QML Interface Development](.agents/rules/qml-instructions.md)** - QML controls, validation, bindings, and UI patterns. Read when working on `inst/qml/*.qml`.
- **[Testing & Test Writing](.agents/rules/testing-instructions.md)** - Test framework, snapshots, and test workflow. Read when working on `tests/testthat/*.R`.
- **[Translation (i18n)](.agents/rules/translation-instructions.md)** - gettext/gettextf/qsTr usage, formatting, plurals. Read when working on `R/*.R`, `inst/qml/*.qml`, or `po/`.
- **[Output Structure](.agents/rules/jasp-output-structure.md)** - Reading/testing serialized output (containers, tables, plots, state). Read when working on `tests/testthat/*.R` or `R/*.R`.
- **[Git Workflow](.agents/rules/git-workflow.md)** - Commit conventions, branch strategy, PR guidelines. Read before any git operations.
- **[Testing in JASP](.agents/skills/test-in-jasp/SKILL.md)** - Running the module in the real JASP Desktop over its RPC interface. Read when jaspTools cannot answer the question: QML form behaviour, column types, what JASP passes to R, a bug a user reports.
- **[Math & Literature Tools](.agents/rules/math-and-literature-tools.md)** - StatsVault literature search, Wolfram/Mathematica, Python symbolic and arbitrary-precision numerics. Machine-level: verify before relying.

## Running R

Agents call R directly. Every `Rscript` call is a fresh process, so source
the preamble first:

```bash
Rscript --no-init-file -e 'source(".agents/r-preamble.R"); agentTestAll()'
```

`.agents/r-preamble.R` loads the project library (`renv::load()`) and configures
jaspTools. Run the one-time setup first, once per checkout:

```bash
Rscript --no-init-file -e 'source(".agents/session_startup.R")'
```

Nothing persists between calls, so make each invocation self-contained. For
anything longer than a line or two, write a scratch `.R` file and run that
instead of fighting shell quoting. Tests take minutes -- never cancel them.

## Working Effectively

### Session Setup (once per checkout)

```bash
Rscript --no-init-file -e 'source(".agents/session_startup.R")'
```

Restores renv, installs the module and jaspTools, sets `module.dirs`.

### After Code Changes

Reinstall the module, then run the analysis or test:

```bash
Rscript --no-init-file -e 'source(".agents/r-preamble.R"); reinstallModule(); agentTestAnalysis("AnalysisName")'
```

`reinstallModule()` comes from the preamble and installs into the project library. Do not use `devtools::load_all()`: with jaspBase 0.20.6 or later, every analysis then fails with "Cannot create QML Form".

### Running Tests

Run via Rscript, sourcing the preamble first:

**Agent-optimized** (preferred -- compact output, returns queryable result object):

```r
# Full test suite -- returns rich S3 result object
x <- agentTestAll()

# Specific analysis tests
x <- agentTestAnalysis("AnalysisName")
```

These return a `jaspAgentTestResults` object. Console output is a compact one-line summary:
```
== Test Results == FAIL: 0 | WARN: 0 | SKIP: 2 | PASS: 72 | Time: 3.6s
```

Query the result object directly:
```r
x$status        # 0 = all passed, 1 = failures
x$summary       # list(fail, warn, skip, pass, time)
x$failures      # data.frame: module | file | test | message
x$warnings      # data.frame: module | file | test | message
x$skips         # data.frame: module | file | test | reason
x$tests         # data.frame: all tests with module | file | context | test | passed | failed | ...
x$errorModules  # named character vector of module-level errors
x$logFile       # path to detailed JSON log (with backtraces)
```

**Human-oriented** (verbose output, for interactive use):
```r
testAll()
testAnalysis("AnalysisName")
```

**Rules:**
- Tests take 300+ seconds to complete -- **NEVER CANCEL**
- Run `agentTestAll()` at session start to verify baseline, and after all fixes
- Use `agentTestAnalysis("Name")` for quick iteration on specific analyses
- Analysis names are the `func` values in `inst/Description.qml`, without `Internal`
- Some tests skip on certain platforms (e.g., Windows) -- expected
- Some stderr noise (ggplot messages, tryCatch errors) may leak through -- expected and minor
- **Long runs:** `agentTestAll()` takes 180-300+ seconds. Never cancel it; see [testing-instructions.md](.agents/rules/testing-instructions.md)

**See [testing-instructions.md](.agents/rules/testing-instructions.md) for detailed test writing guidelines, snapshots, and workflows.**

### Running a Specific Analysis

**With built-in debug dataset:**
```r
options <- jaspTools::analysisOptions("AnalysisName")
options$someOption <- value
set.seed(1)
results <- jaspTools::runAnalysis("AnalysisName", "debug.csv", options, view = FALSE)
```

**From a .jasp file** (an example, or the file a user sent to report a bug):
```r
jaspFile <- "path/to/file.jasp"
set.seed(1)
results  <- jaspTools::runAnalysisFromJaspFile(jaspFile, analysis = 1, view = FALSE)
```

`analysis` is the position or name of the analysis in the file. `jaspTools::examplePath("Name.jasp", source = "library")` finds the examples in `inst/examples/`; `source = "verified"` and `"other"` find those in `tests/testthat/jaspfiles/` (jaspTools after 0.21.0; otherwise give the path).

This needs jaspBase 0.20.6 or later. If `renv.lock` pins an older one, do not upgrade it for this. Use:
```r
allOptions <- jaspTools::analysisOptions(jaspFile)
if (!is.null(attr(allOptions, "analysisName"))) allOptions <- list(allOptions) # only one analysis
options    <- allOptions[[1]]
dataset    <- jaspTools::extractDatasetFromJASPFile(jaspFile)
set.seed(1)
results    <- jaspTools::runAnalysis(attr(options, "analysisName"), dataset, options, view = FALSE)
```

Unlike `runAnalysisFromJaspFile()`, this does not apply `inst/Upgrades.qml`. With a file from an older module version, renamed options are then ignored with only a warning, and output can be missing although the status is `complete`. Rename those options by hand first.

Both ways load only the first dataset of the file. An analysis that uses another one needs [JASP itself](.agents/skills/test-in-jasp/SKILL.md).

**NEVER instantiate jaspResults C++ objects directly** (e.g., `jaspResultsClass$new()`, `create_cpp_jaspResults()`, `jaspBase:::initJaspResults()`). These require JASP Desktop C++ initialization unavailable in headless R sessions. They crash with `Rcpp::not_initialized` or `Expecting an external pointer`. Always use `jaspTools::runAnalysis()` or `agentTestAll()` which handle initialization internally.

### Inspecting Results

Always set `view = FALSE` when running `runAnalysis()` manually. This avoids HTML generation; inspect the returned R object instead.

After `runAnalysis()`, check:
- `results$status` -- `"complete"` or `"fatalError"`
- `results$results` -- nested list of output containers, tables, plots
- `results$results$errorMessage` -- if status is fatalError

### Finding Analysis Names

`func` in `inst/Description.qml` is the name of each analysis. With `hasWrappers: true` there, JASP calls `<func>Internal`. That is the analysis to edit; `<func>` is its wrapper for R syntax. jaspTools takes `<func>` in both cases.

### Test Snapshots

- Snapshots stored in `tests/testthat/_snaps/`
- **NEVER automatically accept snapshot changes** -- always notify user for manual inspection
- When a snapshot is newly created, inform the user

### Repository Structure
```
/
├── R/                           # Backend R analysis functions
├── inst/
│   ├── qml/                     # QML interface definitions
│   ├── Description.qml          # Title, R function and QML form of each analysis
│   ├── examples/                # Example .jasp files of the Data Library
│   ├── help/                    # Markdown help files
│   └── Upgrades.qml             # Version upgrade mappings
├── tests/testthat/              # Unit tests using jaspTools
│   └── jaspfiles/               # .jasp files for tests: verified/, other/
├── AGENTS.md                    # Notes on this module alone
├── .agents/
│   ├── AGENTS.md                # These instructions
│   ├── rules/                   # Rule files (referenced above)
│   ├── skills/                  # Debugging, testing in JASP
│   ├── r-preamble.R             # Per-call R bootstrap
│   └── session_startup.R        # One-time R setup
├── .github/workflows/           # CI/CD automation
├── DESCRIPTION                  # R package metadata
├── NAMESPACE                    # Exported analysis names
└── renv.lock                    # R dependency lockfile
```

### Key Files to Check After Changes
- Always check corresponding test file in `tests/testthat/` when modifying R functions
- For released analyses, update `inst/Upgrades.qml` when renaming QML options to maintain backward compatibility. For unreleased analyses, keep only the current QML/R names.
- Keep `NEWS.md` entries short and user-facing: a few bullets per release, matching the length and tone of earlier entries, without implementation details.

## Critical Safety Rules

- **NEVER change a test to make it pass.** Fix the source code instead. Add or update tests only for an intended change in behaviour, and say so.
- **NEVER automatically accept snapshot changes** -- always notify user for manual inspection.
- **NEVER push/create PRs/merge without explicit human approval.**
- **NEVER use `library()` or `require()`** in R code -- use `package::function()` syntax.
- **NEVER cancel running tests** -- they take 300+ seconds, always let them complete.

## Development Rules

### Dependencies
- Avoid new dependencies -- re-implement simple functions instead of importing a whole package
- If a new dependency is truly needed, add it to DESCRIPTION and update renv.lock

### QML Interface Rules
- QML interfaces in `inst/qml/` define user-facing options passed to R functions
- Each analysis links: `inst/Description.qml` -> `inst/qml/` -> `R/` functions
- QML elements use `name` (camelCase internal) and `title`/`label` (user-facing)
- QML `name` values are the exact R option API. When changing option names, update R reads and dependency vectors to the current names; do not keep old aliases for unreleased analyses.
- Keep maintainable imported QML components when they reduce duplication/clutter. Do not inline or flatten QML solely because `jaspTools::analysisOptions()` cannot see imported components or dynamic bindings.
- Verify QML/R option contracts with source-aware checks across the main QML file and imported components; when tests need defaults tooling cannot derive, pass explicit GUI-equivalent options instead of adding R defaults.
- Preserve dynamic `DropDown.values` when they are the clearer GUI. Use static values plus `enabledOptions` only when that is the intended UX, not as a tooling workaround.
- Document QML elements using `info` property for help generation
- Use existing QML files as examples for structure and style
- Add default values to unit tests when adding new QML options

**See [qml-instructions.md](.agents/rules/qml-instructions.md) for comprehensive QML controls reference, validation patterns, and UI conventions.**

### R Backend Rules
- R functions in `R/` directory are the analyses listed in `inst/Description.qml`
- Use camelCase for all function and variable names
- NEVER use `library()` or `require()` - use `package::function()` syntax
- Access `options` list via `options[["name"]]` notation to avoid partial matching
- Treat GUI options as a strict contract: do not add R-side normalization, alias maps, compatibility layers, or backup defaults for missing QML options in unreleased work. Missing/disconnected options should fail so the QML/R mismatch is fixed.
- For checkbox options, use `if (options[["flag"]])`, not `isTRUE(options[["flag"]])`; `isTRUE()` masks missing options.
- Follow CRAN guidelines for code structure and documentation

**See [r-instructions.md](.agents/rules/r-instructions.md) for complete R function structure, jaspResults API, output components (tables/plots/containers/state), and coding conventions.**

### Input Validation and Error Handling
- **TARGETED VALIDATION ONLY**: Since `options` are validated in the GUI, R functions should NOT check user input validity except for specific cases
- **VALIDATE ONLY**: `dataset` object (data.frame from GUI), `TextField` options, and `FormulaField` options (arbitrary text input)
- Use `gettext()` and `gettextf()` for all user-visible messages (internationalization)
- For `dataset` validation, check: missing values, infinity, negative values, insufficient observations, factor levels, variance
- Example: `.hasErrors(dataset, type = c('observations', 'variance', 'infinity'), all.target = options$variables, observations.amount = '< 3', exitAnalysisIfErrors = TRUE)`
- Validate dataset assumptions automatically when required for analysis validity
- Use footnotes for assumption violations that affect specific cells/values
- Place critical errors that invalidate entire analysis over the results table

### Error Message Guidelines
- Write clear, actionable error messages that prevent user confusion
- Use `gettextf()` with placeholders for dynamic content: `gettextf("Number of factor levels is %1$s in %2$s", levels, variable)`
- For multiple arguments, use `%1$s`, `%2$s` format for translator clarity
- Use `ngettext()` for singular/plural forms
- Never mark empty strings for translation
- Use UTF-8 encoding for non-ASCII characters: `\u03B2` for beta
- Double `%` characters in format strings: `gettextf("%s%% CI for Mean")`

**See [translation-instructions.md](.agents/rules/translation-instructions.md) for comprehensive i18n guidelines including QML qsTr(), R gettext/gettextf/ngettext, formatting rules, and Weblate workflow.**

## CI/CD Pipeline
- GitHub Actions in `.github/workflows/unittests.yml` runs on every push
- Triggers on changes to R, test, or package files
- Uses jasp-stats/jasp-actions reusable workflow

## Git Workflow

- **ALWAYS work on feature branches** -- never commit directly to `master`
- **NEVER push/create PRs/merge without explicit human approval**
- Before every commit, go through the Pre-Commit Requirements in [git-workflow.md](.agents/rules/git-workflow.md)
- Commit locally freely, but wait for approval before pushing to remote

## Common Tasks

### Adding New Analysis

1. Create R function in `R/` directory following camelCase naming
2. Add QML interface in `inst/qml/`
3. Define analysis in `inst/Description.qml`
4. Add unit tests in `tests/testthat/`
5. Run `agentTestAll()` to validate (300+ seconds, NEVER CANCEL)

### Modifying Existing Analysis

1. Update R function maintaining existing interface
2. Update QML if adding/changing options
3. Update unit tests and expected results
4. Add upgrade mapping to `inst/Upgrades.qml` if renaming options for a released analysis
5. Run tests: `agentTestAll()` (NEVER CANCEL, 300+ seconds)

### Detailed Development Process
- **Step 1**: Create main analysis function with `jaspResults`, `dataset`, `options` arguments
- **Step 2**: **CRITICAL** - Use `.quitAnalysis()` for `dataset`, `TextField`, `FormulaField` validation only
- **Step 3**: Create output tables/plots with proper dependencies, citations, column specs
- Use `createJaspTable()`, `createJaspPlot()`, `createJaspHtml()` for output elements
- Always set `$dependOn()` for proper caching and state management
- Use containers for grouping related elements, state objects for reusing computed results
