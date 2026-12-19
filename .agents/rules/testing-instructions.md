---
paths:
  - "**/tests/testthat/**"
  - "**/inst/examples/**"
---

# Tests

Use the test commands in the Tests section of `.agents/AGENTS.md`. Check `x$status` (0 for success), `x$summary$error`, `x$errorModules`, `x$failures` and `x$warnings`. Use `x$logFile` for backtraces. If an option was ignored, verify the intended setting and output before claiming coverage. Caught errors in the log and platform-specific skips can be expected. Never reduce coverage to speed up a run.

## Test groups

| Group | `.jasp` files | Test files | What it is |
|-------|---------------|------------|------------|
| `library` | `inst/examples/` | `test-library-<file>.R` | Examples in the Data Library |
| `verified` | `tests/testthat/jaspfiles/verified/` or a script alone | `test-verified-<name>.R` | Results checked against a named source |
| `other` | `tests/testthat/jaspfiles/other/` | `test-other-<file>.R` | Files inspected by a person |
| `regression` | `tests/testthat/jaspfiles/regression/` only if needed | `test-regression-<analysisname>.R` | Development tests |

The references of a test file are in `tests/testthat/_snaps/<test file without "test-" and ".R">/`: tables as `*.table.json`, HTML as `*.html`, plots as `*.svg` with their data in `reference_plotobject/`.

Keep shared `helper-*.R` files and snapshot setup files. Treat legacy `test-example-*` files as protected library tests. Leave unclassified tests in place unless asked to sort them.

### Protected tests

`library`, `verified`, `other` and `test-<analysisname>.R` are protected: their tests, `.jasp` files and references. When one fails, the code is wrong until you can show otherwise. Two reasons allow a change:

- **The test or its reference is wrong**, and you have evidence from outside the module: a published result, another package, a derivation.
- **The result changes on purpose**, because the user asked for a change that shows in it.

1. Present the evidence and get approval before editing.
2. Commit only the approved changes separately.
3. Document them under `Changed protected tests` in the briefing and pull request. Include the file, old and new results, reason and evidence. Request maintainer review.

Suggest new protected tests for a person to supply or inspect. Never hand-edit tests generated from `.jasp` files. Regenerate them with `jaspTools::makeTestsFromExamples(overwrite = TRUE)` only when explicitly asked.

## Regression tests

Add tests here for every bug you fix, and for new output, options and calculations. Change or remove them when the behaviour they describe changes on purpose, and say so in the briefing.

- Use one file per affected analysis with its name in lowercase. `agentTestAnalysis()` matches this name or a literal `runAnalysis("AnalysisName"` call.
- State the expected behaviour and issue number in the title. For bugs, verify the test fails before the fix.
- Check the affected value or message directly. Use snapshots when the whole output matters.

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
- **Errors:** `results[["status"]]` is `"validationError"` for a failed input check and `"fatalError"` for an unexpected analysis error, with the message in `results[["results"]][["errorMessage"]]`. `runAnalysis()` itself stops when the form refuses an option.

Use the element paths printed by `agentRunAnalysis()` to write assertions.

### From a bug report

A `.jasp` file that a user sent may hold private data. Reproduce the bug with it, but do not commit it. Find the few options and rows that cause the bug, and write the test with made-up data. Only if that is not possible, and the user confirms that the file may be published, put it into `jaspfiles/regression/`:

```r
jaspFile <- testthat::test_path("jaspfiles", "regression", "issue-1234.jasp")
results  <- jaspTools::runAnalysisFromJaspFile(jaspFile, analysis = 1)
```

### Numerical tolerance

Table snapshots allow `max(atol, rtol * max(abs(old), abs(new)))`. Defaults are `atol = 1e-12` (0 for p-values) and `rtol = 1e-8`. For platform differences in optimizers or MCMC, use the smallest justified tolerance that still catches meaningful changes.

```r
jaspTools::local_table_snapshot_tolerance(rtol = 1e-5)   # at the top of the file
jaspTools::expect_snapshot_table(table, "model", columns = list(estimate = list(atol = 1e-4)))
```

`expect_equal_plots()` has a `tolerance` for the data of the plot. Never raise a tolerance just to make a test pass.

## Snapshot review

A new or changed snapshot fails the test and leaves a candidate (`*.new.*`) next to the reference. The user approves it before there is a pull request:

1. Find out why it changed. If you did not intend it, fix the code.
2. Open the review page for the user with `showToUser(x$snapshotReviews)`, or give them its path. It shows tables and figures before and after, with the differences marked. Say what changed and why. `jaspTools::reviewSnapshots(".")` makes the page without running the tests.
3. The user accepts or declines each change there, can add comments, and exports the decisions to a file. Apply it with `jaspTools::applySnapshotReview("<file>.json", ".")`, and act on the comments it returns.
4. Run the tests again, and commit the accepted references. Never commit candidates.

- Accept snapshots yourself only on explicit request. “Fix the tests” or “open a pull request” gives no such permission. Use `jaspTools::acceptSnapshots("<test file without test- and .R>/<snapshot>", ".")` for each authorized, explained change. Report each in the briefing and pull request. [Protected tests](#protected-tests) require separate approval.
- Never rename candidates, write the decisions file, or call `testthat::snapshot_accept()`.
- A plot that passes with the warning "accepted by structural fallback" looks different, although its data are the same. Report it.
- References are never removed automatically. When you remove or rename a regression test, delete its references in the same commit.

## Maintenance

Only migrate legacy `expect_equal_tables()` tests when asked. Preview with `jaspTools::migrateSnapshotTests(".")` before using `apply = TRUE`. For generated fixtures use `jaspTools::examplePath("<file>.jasp", source = "library")` with source `library`, `verified` or `other`.
