---
paths:
  - "**/tests/testthat/*.R"
---

# JASP Testing Instructions

Modules test their analyses with `jaspTools`, on top of testthat and vdiffr. All tests must pass before you commit code. The [jaspTools README](https://github.com/jasp-stats/jaspTools#3-testing-jasp-analyses) is the reference for the functions below.

## 1) Running Tests

Run via Rscript. Every call is a fresh process, so source the preamble first:

```bash
Rscript --no-init-file -e 'source(".agents/r-preamble.R"); agentTestAll()'
```

In the JASP container, set up jaspTools once from the jasp-desktop that is there, then use the command above:

```bash
Rscript --no-init-file -e '
  renv::load()
  library(jaspTools)
  setupJaspTools(pathJaspDesktop = "/opt/jasp-desktop", installJaspModules = FALSE, installJaspCorePkgs = FALSE)
'
```

The R calls below go inside the `-e` expression, after the preamble.

```r
x <- agentTestAll()                                       # the whole suite
x <- agentTestAnalysis("AnalysisName")                    # one analysis, with the tests of its example files
x <- agentTestAnalysis("AnalysisName", includeAll = FALSE) # only test-<analysisname>.R
```

The result has `$status` (0 = all passed), `$summary`, `$failures`, `$warnings`, `$skips`, `$tests`, `$errorModules`, `$logFile` (JSON with backtraces) and `$snapshotReviews` (an HTML report per module with changed or new snapshots). `testAll()` and `testAnalysis("AnalysisName")` do the same with verbose output for people.

- The full suite takes 5 minutes or more. Let it finish: **never cancel it**, and never reduce the suite to make it faster.
- Analysis names are the `func` values in `inst/Description.qml`, without `Internal`.
- Skips on some platforms (e.g., Windows), deprecation warnings and some stderr noise are expected.

## 2) Files in `tests/testthat/`

| File | Content |
|------|---------|
| `test-<analysisname>.R` | Handwritten tests of one analysis |
| `test-library-<name>.R`, `test-verified-<name>.R`, `test-other-<name>.R` | Generated from the `.jasp` file with that name. Regenerate them, do not edit them |
| `_snaps/<test file>/` | References: `*.table.json`, `*.html`, `*.svg`, and the plot structures in `reference_plotobject/` |
| `_snaps/**/*.new.*` | Candidates that wait for a review. Do not commit them (only the CI workflow that generates tests does) |
| `jaspfiles/verified/`, `jaspfiles/other/` | `.jasp` files for tests. The Data Library examples are in `inst/examples/` |
| `setup-snapshots.R` or similar | Calls `jaspTools::preserveSnapshotReferences()`. Keep it |

## 3) Writing Tests

```r
test_that("Main table results match", {
  options <- jaspTools::analysisOptions("AnalysisName")
  options$dependent <- "contNormal"
  options$group     <- "contBinom"
  set.seed(1)
  results <- jaspTools::runAnalysis("AnalysisName", "test.csv", options)

  table <- results[["results"]][["mainTable"]]
  jaspTools::expect_snapshot_table(table, "main-table")
})

test_that("Descriptives plot matches", {
  # ... options and results as above ...
  plotName <- results[["results"]][["descriptivesPlot"]][["data"]]
  testPlot <- results[["state"]][["figures"]][[plotName]][["obj"]]
  jaspTools::expect_equal_plots(testPlot, "descriptives")
})
```

- **Tables:** `expect_snapshot_table(node, name)` takes the **whole table node**, not its `[["data"]]`. It checks values, column definitions, cell types, footnotes and table errors.
- **HTML output:** `expect_snapshot_html(node, name)`.
- **Plots:** `expect_equal_plots(plot, name)`. Its `dir` argument is deprecated.
- **Names** must be unique within the test file. Use lower-case letters, digits, `_` and `-`.
- **Errors of an analysis:** check `results[["status"]]` (`"validationError"` for failed input checks, `"fatalError"` for a crash) and the message in `results[["results"]][["errorMessage"]]`.
- Use `"test.csv"`, a jaspTools dataset that never changes. `"debug.csv"` may change. A data.frame works too.
- One output element per `test_that()`, with a title that says what is tested. Cover several option combinations and the error conditions.
- Check computations against something independent where you can (a published example, another package), not only against their own snapshot.

**Older tests** compare with `expect_equal_tables(table[["data"]], list(...))`. They keep working, but write new table tests as snapshots. `jaspTools::migrateSnapshotTests(".")` lists the old ones, and converts them with `apply = TRUE`. Convert them only when asked.

### Numerical tolerance

Continuous values pass when they differ by at most the larger of `atol` (1e-12) and `rtol` (1e-8) times the larger of the two absolute values. For p-values `atol` is 0. Optimizers and MCMC can differ more between platforms. Then set a tolerance that covers this difference and still detects a change that matters:

```r
jaspTools::local_table_snapshot_tolerance(rtol = 1e-5)   # at the top of the file
jaspTools::expect_snapshot_table(table, "model", columns = list(estimate = list(atol = 1e-4)))
```

Never raise a tolerance just to make a test pass. For plots, `expect_equal_plots()` has a `tolerance` argument for the comparison of the plot data, which decides when the SVG differs.

### Tests from .jasp files

`jaspTools::makeTestsFromExamples()` writes a test file for every `.jasp` file that has none: from `inst/examples/` (`source = "library"`) and from `tests/testthat/jaspfiles/` (`"verified"`, `"other"`). The tests run the R syntax of each analysis on the data of the file. With `overwrite = TRUE` it regenerates existing tests.

To use such a file in a test of your own:

```r
jaspFile <- jaspTools::examplePath("Example Name.jasp", source = "library") # or "verified", "other"; needs jaspTools after 0.21.0
set.seed(1)
results  <- jaspTools::runAnalysisFromJaspFile(jaspFile, analysis = 1, view = FALSE)
```

CI runs the tests with the jaspBase of `renv.lock`. If that is older than 0.20.6, use the second variant under "Running a Specific Analysis" in the main instructions.

## 4) New and Changed Snapshots

A new or changed snapshot **fails the test** and leaves a candidate (`*.new.*`) next to the reference. A person reviews it:

1. Find out why it changed. If you did not intend it, fix the code.
2. Give the user the HTML report: the path in `x$snapshotReviews`, or `jaspTools::reviewSnapshots(".")`, which returns it. It shows reference, candidate and differences of tables, HTML and plots, and works offline. Say what changed and why.
3. The user accepts, declines or comments, and exports the decisions as JSON. Apply them with `jaspTools::applySnapshotReview("<file>.json", ".")`. It returns a row per snapshot with `status` and `comment`. Act on the comments.
4. Run the tests again.

**NEVER accept a snapshot yourself:** do not write the decisions file, rename candidates, or call `testthat::snapshot_accept()`. A matching rerun removes a candidate by itself.

A plot whose SVG changed while its data are the same passes with a warning ("accepted by structural fallback"). Report these too. References are never removed automatically: when you remove or rename an expectation on purpose, delete its reference in the same commit, and say so.

## 5) Workflow

1. Before you change code, run `agentTestAll()` as a baseline. If something fails already, tell the user.
2. Change the code, then `reinstallModule()` and `agentTestAnalysis("AnalysisName")`.
3. Add or update tests for new or changed output, options and calculations. Test a bug fix with a case that failed before.
4. Run `agentTestAll()` at the end.

If a test fails that you did not expect to change, fix the code, not the test. Change an expectation only when the new behaviour is intended and verified, and name every such change to the user.
