---
paths:
  - "**/tests/testthat/**"
  - "**/inst/examples/**"
---

# Tests

Modules test their analyses with jaspTools, on top of testthat and vdiffr. The [jaspTools README](https://github.com/jasp-stats/jaspTools#3-testing-jasp-analyses) is the reference for its functions.

## 1) Running Tests

```bash
Rscript --no-init-file -e 'source(".agents/r-preamble.R"); reinstallModule(); agentTestAnalysis("AnalysisName")'
```

- `agentTestAnalysis("AnalysisName")` runs all tests of one analysis, in every group. `agentTestAll()` runs everything and takes 5 minutes or more. Never cancel it, and never reduce the tests to make it faster.
- Both print a short summary, with at most 20 failed tests, and return `$status` (0 = all passed), `$summary`, `$failures`, `$warnings`, `$skips`, `$tests`, `$errorModules`, `$logFile` (JSON with backtraces) and `$snapshotReviews`.
- Messages and caught errors of the analyses go to a file, which the summary names. They and skips on some platforms are normal. Judge by the summary and `$failures`.

## 2) The Four Groups

| Group | `.jasp` files | Test files | What it is |
|-------|---------------|------------|------------|
| `library` | `inst/examples/` | `test-library-<file>.R` | Examples of high quality, which users open from the Data Library |
| `verified` | `tests/testthat/jaspfiles/verified/`, or none for a script | `test-verified-<name>.R` | Results validated against a known source, which the test or file names |
| `other` | `tests/testthat/jaspfiles/other/` | `test-other-<file>.R` | Files that a person has inspected, less polished than the examples |
| `regression` | `tests/testthat/jaspfiles/regression/`, only if a test needs one | `test-regression-<analysisname>.R` | Tests that developers and agents add along the way |

The references of a test file are in `tests/testthat/_snaps/<test file without "test-" and ".R">/`: tables as `*.table.json`, HTML as `*.html`, plots as `*.svg` with their data in `reference_plotobject/`.

Files named `test-<analysisname>.R` mix all of this, because they are from before this division. Treat them as protected. Do not sort or move their tests unless asked.

Other files: `helper-*.R` hold what several test files share, `setup-snapshots.R` (or a similar name) keeps references from being deleted. Keep both.

### Protected tests

`library`, `verified`, `other` and `test-<analysisname>.R` are protected: their tests, `.jasp` files and references. When one fails, the code is wrong until you can show otherwise. Two reasons allow a change:

- **The test or its reference is wrong**, and you have evidence from outside the module: a published result, another package, a derivation.
- **The result changes on purpose**, because the user asked for a change that shows in it.

Then:

1. Ask the user before you change anything, with the evidence.
2. Change only what the reason covers, in a commit of its own.
3. List every changed test in the briefing and in the pull request, under the heading `Changed protected tests`: the file, the old and the new result, the reason and the evidence. Ask for a review by a maintainer of the module.

Never add a protected test by yourself either. Suggest it, and let a person provide or inspect the file.

### Regression tests

Add tests here for every bug you fix, and for new output, options and calculations. Change or remove them when the behaviour they describe changes on purpose, and say so in the briefing.

- One file per analysis, with the name of the analysis in lower case. `agentTestAnalysis()` finds it by this name, and other files by a `runAnalysis("AnalysisName"` in them. A bug in several analyses gets a test in the file of each.
- The title says what must hold, with the link of the issue: `test_that("CI is missing, not wrong, for one observation (jasp-issues#1234)", ...)`.
- Make sure that the test fails without your change.
- Check what the bug was about, not the whole output. A test that checks one value or message needs no snapshot, and does not fail when something else changes.

## 3) Writing a Regression Test

```r
test_that("effect size has the sign of the difference (jasp-issues#1234)", {
  options <- jaspTools::analysisOptions("TTestIndependentSamples")
  options$dependent  <- "contNormal"
  options$group      <- "contBinom"
  options$effectSize <- TRUE
  set.seed(1)
  results <- jaspTools::runAnalysis("TTestIndependentSamples", "test.csv", options)

  row <- results[["results"]][["ttest"]][["data"]][[1]]
  testthat::expect_equal(sign(row[["d"]]), sign(row[["t"]]))
})
```

- **Data:** `"test.csv"` comes with jaspTools and never changes; `"debug.csv"` may change. A small data.frame in the test is often clearest.
- **A whole table:** `jaspTools::expect_snapshot_table(results[["results"]][["ttest"]], "main-table")` takes the table itself, not its `[["data"]]`. It checks values, columns, types, footnotes and errors.
- **HTML output:** `jaspTools::expect_snapshot_html(element, "name")`.
- **A plot:**
  ```r
  plotName <- results[["results"]][["descriptivesPlot"]][["data"]]
  jaspTools::expect_equal_plots(results[["state"]][["figures"]][[plotName]][["obj"]], "descriptives")
  ```
- **Names of snapshots** must be unique within the file: lower-case letters, digits, `_` and `-`.
- **Errors:** `results[["status"]]` is `"validationError"` for a failed input check and `"fatalError"` for a crash, with the message in `results[["results"]][["errorMessage"]]`. `runAnalysis()` itself stops when the form refuses an option.
- In tests, `runAnalysis()` is quiet and opens nothing.

`agentRunAnalysis()` prints the path of each element. Use it to find what to test.

### From a bug report

A `.jasp` file that a user sent may hold private data. Reproduce the bug with it, but do not commit it. Find the few options and rows that cause the bug, and write the test with made-up data. Only if that is not possible, and the user confirms that the file may be published, put it into `jaspfiles/regression/`:

```r
jaspFile <- testthat::test_path("jaspfiles", "regression", "issue-1234.jasp")
results  <- jaspTools::runAnalysisFromJaspFile(jaspFile, analysis = 1)
```

### Numerical tolerance

Continuous values in a table snapshot pass when they differ by at most the larger of `atol` (1e-12) and `rtol` (1e-8) times the larger of the two absolute values. For p-values, `atol` is 0. Optimizers and MCMC differ more between platforms. Then set a tolerance that covers this difference and still detects a change that matters:

```r
jaspTools::local_table_snapshot_tolerance(rtol = 1e-5)   # at the top of the file
jaspTools::expect_snapshot_table(table, "model", columns = list(estimate = list(atol = 1e-4)))
```

`expect_equal_plots()` has a `tolerance` for the data of the plot. Never raise a tolerance just to make a test pass.

### Older tests

`expect_equal_tables(table[["data"]], list(...))` compares with a flat list of the values, row by row, with the fields of each row in alphabetical order. It keeps working. `jaspTools::migrateSnapshotTests(".")` lists these tests and converts them with `apply = TRUE`. Do this only when asked.

## 4) Tests From `.jasp` Files

The test files of `library`, `verified` and `other` are generated: `jaspTools::makeTestsFromExamples()` writes one for every `.jasp` file that has none. They run the R syntax of each analysis on the data of the file. In some modules CI does this for new files. Never edit them by hand. Generate them again (`overwrite = TRUE`) only when asked, because this replaces protected tests.

`jaspTools::examplePath("<file>.jasp", source = "library")` gives the path of such a file; the other sources are `"verified"` and `"other"`.

## 5) New and Changed Snapshots

A new or changed snapshot fails the test and leaves a candidate (`*.new.*`) next to the reference. The user approves it before there is a pull request:

1. Find out why it changed. If you did not intend it, fix the code.
2. Open the review page for the user with `showToUser(x$snapshotReviews)`, or give them its path. It shows tables and figures before and after, with the differences marked. Say what changed and why. `jaspTools::reviewSnapshots(".")` makes the page without running the tests.
3. The user accepts or declines each change there, can add comments, and exports the decisions to a file. Apply it with `jaspTools::applySnapshotReview("<file>.json", ".")`, and act on the comments it returns.
4. Run the tests again, and commit the accepted references. Never commit candidates.

- **Accept snapshots yourself only when the user explicitly asks for it.** "Fix the tests" or "open a pull request" is not such a request. Then name each one: `jaspTools::acceptSnapshots("<test file without test- and .R>/<snapshot>", ".")`. An error lists those that are pending. Accept only what the user meant, never a change that you cannot explain. Say in the briefing and in the pull request which ones you accepted. Protected tests also need what [Protected tests](#protected-tests) asks for.
- Never rename candidates, write the decisions file, or call `testthat::snapshot_accept()`.
- A plot that passes with the warning "accepted by structural fallback" looks different, although its data are the same. Report it.
- References are never removed automatically. When you remove or rename a regression test, delete its references in the same commit.
