# JASP Module

This is a JASP module: QML forms for the user, R functions for the computations.

Follow these instructions first, and search further only where they are incomplete or wrong. Be concise in all replies and commit messages.

## Set Up

Agents call R with `Rscript`. Once per checkout, and whenever R says that something is missing:

```bash
Rscript --no-init-file .agents/setup.R
```

It is safe to repeat, and ends with `READY`, or with `NOT READY` and what to do. The packages of the module go into its renv library, in the versions of `renv.lock`. The packages for testing (jaspTools, jaspSyntax, testthat, vdiffr) go into a library that all modules share.

- The paths of R and JASP are at the end of this file, under *This Computer*. Use them in place of `Rscript` and for [tests in JASP](.agents/skills/test-in-jasp/SKILL.md).
- **Never run `renv::snapshot()`, and never add packages for testing to `renv.lock` or `DESCRIPTION`.**

## Run an Analysis

Every `Rscript` call is a new process, so source the preamble first. For more than a line or two, write a scratch `.R` file.

```bash
Rscript --no-init-file -e 'source(".agents/r-preamble.R"); agentTestAnalysis("AnalysisName")'
```

After each change to R or QML, call `reinstallModule()` first, in the same or an earlier call. Run nothing else in R at the same time, because an installation fails while another process uses the module. Do not use `devtools::load_all()`: every analysis then fails with "Cannot create QML Form".

```r
options <- analysisOptions("AnalysisName")    # the defaults of the QML form
options$dependent <- "contNormal"
set.seed(1)
results <- agentRunAnalysis("AnalysisName", "test.csv", options)              # a built-in dataset, or a data.frame
results <- agentRunAnalysis(jaspFile = "path/to/file.jasp", analysis = 1)     # data and options of a .jasp file
results <- agentRunAnalysis(syntax = jaspTTests::TTestOneSample(data = mtcars, dependent = ~ mpg))
```

`agentRunAnalysis()` prints the status, errors, tables and plots as short text, each with its path in `results`. `plotDir = "<folder>"` saves the plots as PNG files for you to look at. Large output is cut to about 8,000 characters and names what is missing: `print(results, show = "<title or path>", maxRows = 50)` prints single elements. Never print `results` or parts of it with `str()` or as JSON. More: [output structure](.agents/guides/jasp-output-structure.md).

- **Make no HTML output while you develop or test.** Use `agentRunAnalysis()`, not `runAnalysis()`. Only when a person should see the output, call `showToUser(results)`, which opens it in their browser.
- The name of an analysis is its `func` in `inst/Description.qml`. With `hasWrappers: true` there, the function to edit is `<func>Internal`; `<func>` is its generated wrapper for R syntax.
- `analysis` is the position or name in the file. Only the first dataset of a file is loaded.
- Never create jaspResults objects yourself (`jaspBase:::initJaspResults()` and the like). They need JASP and crash R.

When R cannot answer the question (how the form behaves, what JASP passes to R, what is kept between runs, a bug a user sees), run the module in the real JASP: it can be controlled over RPC or MCP, see [test-in-jasp](.agents/skills/test-in-jasp/SKILL.md).

## Test

```r
x <- agentTestAnalysis("AnalysisName")   # while you work
x <- agentTestAll()                      # at the end
```

Both print a summary. `x$failures`, `x$warnings` and `x$logFile` have the details. The whole suite takes 5 minutes or more, and prints little before the end: run it in the background if your tool limits the time of a command. **Never cancel it.**

There are four groups of tests, in files named `test-<group>-<name>.R`:

| Group | What | You may |
|-------|------|---------|
| `library` | The examples in `inst/examples/`, which users see | only run them |
| `verified` | Results checked against a known source | only run them |
| `other` | `.jasp` files that a person has checked | only run them |
| `regression` | Tests added during development | add and change them |

- **Never change a protected test (the first three groups), its `.jasp` file or its references to make it pass.** If the test itself is clearly wrong, or a result changes on purpose, follow [Protected tests](.agents/rules/testing-instructions.md#protected-tests) and say so to the user and in the pull request.
- Files named `test-<analysisname>.R` are from before this division. Treat them as protected, and add new tests to `test-regression-<analysisname>.R`.
- **The user approves every new or changed snapshot before there is a pull request**, in the review page that compares tables and figures: `showToUser(x$snapshotReviews)`. Accept snapshots yourself only when the user explicitly asks for it, see [Snapshots](.agents/rules/testing-instructions.md#5-new-and-changed-snapshots).

## Workflow

Work on a branch, never on `master`. To fix a bug, use the skill [fix-bug](.agents/skills/fix-bug/SKILL.md), which has the details of these steps.

1. Look for open pull requests that already do this. If there is one, tell the user before you go on.
2. Look for issues that are the same or closely linked, in `jasp-stats/jasp-issues` and `jasp-stats/INTERNAL-jasp`, so that they can be solved together.
3. Make the change, with its tests.
4. Run all tests, to see that nothing else changed.
5. Examine what else the change affects: other analyses that use the code, saved `.jasp` files, R syntax, other modules.
6. Solve the problems you find, and go back to step 4.
7. Commit with informative messages, brief the user, let them approve changed snapshots in the review page, and ask whether to open a pull request.

**Never push, open a pull request or merge without the explicit approval of the user.** Commits, pull requests and the briefing: [git workflow](.agents/guides/git-workflow.md).

Every change also needs:

- an entry in `NEWS.md` if users notice it: one short bullet in the top section, under `## Added`, `## Changed`, `## Fixed` or `## Deprecated / Removed`, with the link of the issue at the end;
- an upgrade in `inst/Upgrades.qml` if it renames an option, a value or an analysis that was released;
- `Version:` in `DESCRIPTION` left alone, because CI raises it after each merge.

A new analysis needs its function in `R/`, its form in `inst/qml/`, its entry in `inst/Description.qml`, its export in `NAMESPACE`, regression tests and an entry in `NEWS.md`.

## Code

Read the rules for the files you change before you change them. Claude Code loads them by itself.

| Files | Rules |
|-------|-------|
| `R/*.R`, `inst/qml/*.qml` | [Module architecture](.agents/rules/jasp-module-architecture.md) |
| `R/*.R` | [R code](.agents/rules/r-instructions.md) |
| `inst/qml/*.qml` | [QML forms](.agents/rules/qml-instructions.md) |
| `tests/testthat/` | [Tests](.agents/rules/testing-instructions.md) |

Read a guide when your change is about its subject. They are never loaded by themselves.

| Subject | Guide |
|---------|-------|
| Tables | [jasp-tables.md](.agents/guides/jasp-tables.md) |
| Plots | [jasp-plots.md](.agents/guides/jasp-plots.md) |
| Containers, HTML output, error messages | [jasp-containers-and-errors.md](.agents/guides/jasp-containers-and-errors.md) |
| `$dependOn()`, caching with `createJaspState()` | [jasp-dependencies-and-state.md](.agents/guides/jasp-dependencies-and-state.md) |
| Text that users see, in R or QML | [translation.md](.agents/guides/translation.md) |
| Reading results in R | [jasp-output-structure.md](.agents/guides/jasp-output-structure.md) |

- Avoid new dependencies. If one is needed, ask the user, add it to `DESCRIPTION`, and add it and its missing dependencies to `renv.lock` with `renv::record("<package>@<version>")`, which leaves the other packages alone.
- Do not edit generated files: `R/*Wrapper.R` (from the QML forms, by CI), `man/` and a `NAMESPACE` made by roxygen2 (`#' @export`, then `roxygen2::roxygenise()`), and translations in `po/`, `inst/po/` and `inst/qml/translations/`.
