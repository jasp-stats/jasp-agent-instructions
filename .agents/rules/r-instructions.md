---
paths:
  - "**/R/*.R"
---

# R Instructions

## 1) Core Basics

- **Main entry point (name matters):**
  - The R function name **must match** the case-sensitive `func` in `inst/Description.qml`. With `hasWrappers: true` there (or `hasWrapper: true` for one analysis) it is `<func>Internal`, and `<func>` is the wrapper for R syntax.
  - Signature is always:
    ```r
    AnalysisName <- function(jaspResults, dataset, options) { ... }
    ```
    Only an analysis that lets the user choose between datasets has a fourth argument, `datasets` (see [jasp-module-architecture.md](jasp-module-architecture.md)).
  - `jaspResults` is a container that stores all of the analysis output and byproducts (if they are supposed to be kept for later use).
  - `dataset` is a data.frame with the selected columns of the dataset in JASP, in the types the user chose
  - `options` are the UI choices from QML; **do not rename** option keys (they're your API).
  - Read GUI options directly with `options[["name"]]`; do not add R-side normalization, old-name aliases, compatibility maps, or backup defaults for missing QML options in unreleased work.
  - For checkbox options, use `if (options[["flag"]])`, not `isTRUE(options[["flag"]])`; `isTRUE()` hides missing/disconnected options by treating them like `FALSE`.
  - Keep option names in `$dependOn()` vectors synchronized with current QML `name:` values.
  - Do not silently override a visible GUI choice in R (e.g., computing t-tests while the GUI shows z); constrain the GUI instead and upgrade saved files (see the QML instructions).
  - Options whose control is hidden or disabled in the current configuration still arrive with their last value. Guard those reads so the analysis skips the option quietly instead of erroring or showing unavailable output.

- **Recommended structure (3 roles):**
  1) **Main function** orchestrates and wires output elements.
  2) **create* functions** declare output markup (tables/plots/text).
  3) **fill* (or compute*) functions** compute results and fill outputs.

- **Dependencies (cache & reuse):**
  Add `$dependOn()` to every output (table/plot/text/container/state) so JASP knows when to reuse or drop it.
  Outputs nested within containers inherit all dependencies from the container.

- **NEVER instantiate jaspResults C++ objects directly** (e.g., `jaspResultsClass$new()`, `create_cpp_jaspResults()`, `jaspBase:::initJaspResults()`). These require JASP Desktop C++ initialization unavailable in headless R sessions. They crash with `Rcpp::not_initialized` or `Expecting an external pointer`. Always use `jaspTools::runAnalysis()` or `agentTestAll()` which handle initialization internally.

- **Errors:**
  - Catch run-time errors with `try(...)` and report via `$setError()`.
  - Wrap user-visible text with `gettext()` / `gettextf()` for translation.

---

## 2) Input Validation

Validate the `dataset` with `.hasErrors()`. It stops the analysis with a clear message (status `"validationError"`) if you set `exitAnalysisIfErrors = TRUE`; otherwise it returns the errors. `options` input is validated in the QML automatically.
Do not compensate for missing ordinary GUI options in R. Defaults belong in QML controls; if an option is absent, fix the QML/R mapping instead of adding fallback code. The exceptions are targeted validation for arbitrary user text, such as `TextField` and `FormulaField` options.

Common checks (prefix arguments with the check name):
```r
.hasErrors(
  dataset, type = c("factorLevels", "observations", "variance", "infinity", "missingValues"),
  factorLevels.target = options$variables,
  factorLevels.amount = "< 2",
  observations.target = options$variables,
  observations.amount = "< 2",
  exitAnalysisIfErrors = TRUE
)
```
Other useful checks:
- `limits.min/max` (inclusive bounds),
- `varCovData.target/corFun` (positive-definiteness),
- `modelInteractions` (ensure lower-order terms exist).

---

## 3) Output Components

For detailed patterns, examples, and lifecycle guides:

- Tables: see [jasp-tables.md](jasp-tables.md)
- Plots: see [jasp-plots.md](jasp-plots.md)
- Containers, HTML, errors: see [jasp-containers-and-errors.md](jasp-containers-and-errors.md)
- State/caching: see [jasp-state-management.md](jasp-state-management.md)

**Quick API reference:**

| Element | Create | Key properties |
|---------|--------|----------------|
| Table | `createJaspTable(title)` | `$addColumnInfo()`, `$setData(df)`, `$addRows()`, `$addFootnote()`, `$setError()`, `$showSpecifiedColumnsOnly` |
| Plot | `createJaspPlot(title, width, height)` | `$plotObject <- ggplot(...)`, `$setError()` |
| HTML | `createJaspHtml(text)` | `$text`, `$dependOn()` |
| Container | `createJaspContainer(title)` | `$dependOn()` (propagates to children), nest freely |
| State | `createJaspState()` | `$object` (store/retrieve), `$dependOn()` |

All displayed elements also support `$position`, `$addCitation()` and `$info` (help text for the output). `dependencies` and `position` can be given when you create an element: `createJaspTable(title, dependencies = jaspDeps(options = c("a", "b")), position = 1)`.

**Helpers in jaspBase**, use them instead of your own:

| Helper | Use |
|--------|-----|
| `x <- container[["key"]] %setOrRetrieve% createJaspTable(...)` | Get an element, or create and attach it. With `createJaspState(object)` on the right it returns the object |
| `.setSeedJASP(options)` | Sets the seed of the `SetSeed` control |
| `excludeNaListwise(dataset, columns)` | Listwise deletion |
| `createMixedColumn(values, types)`, `createMixedRow(value, type)` | Cells of different types in one table column |
| `isTryError()`, `.extractErrorMessage()` | Errors of `try()` |

In modules whose `NAMESPACE` has `import(jaspBase)`, they and the `createJasp*()` functions need no `jaspBase::`.

---

## 4) Style & Conventions

- **Follow the [R style guide](https://github.com/jasp-stats/jasp-desktop/blob/development/Docs/development/r-style-guide.md):**
  - Indent with 2 spaces, never tabs. At most 120 characters per line. Assign with `<-`.
  - An opening brace stays on the line of its statement. Leave out braces around a single statement.
  - Write `return()` explicitly in the branches of an `if`.
  - Start each file with the copyright notice that the other files have.
  - Mark to-dos as `# TODO(username) ...`.
- Keep functions short; prefer pure helpers; avoid global state; no I/O or printing in analyses.
- **Naming:**
  - Helpers start with a dot, e.g., `.computeFoo()`, `.fillBarTable()`, `.plotBaz()`.
  - Stable keys in `jaspResults[["..."]]` (don't rename them later).
- **Internationalization:** All visible text via `gettext()`/`gettextf()`.
- **Performance:** Read only needed columns; postpone decoding; reuse `createJaspState()` when multiple outputs share results.
- **Robustness:** Validate early; guard long loops with `if (!ready) return()`; wrap risky code in `try()` and call `$setError()`.
- **Reproducibility:** Set column formats explicitly in tables; document assumptions in footnotes/citations.
- **Alignment:** Align related assignments at the arrow, and the arguments of a call that does not fit on one line at the equals sign:
  ```r
  variableOne  <- foo()
  variableFive <- foo()

  out <- foo(
    argumentOne  = variableOne,
    argumentFive = variableFive
  )
  ```

---

## 5) Minimal main() template (copy/paste)

```r
MyAnalysis <- function(jaspResults, dataset, options) {

  ready <- length(options[["variables"]]) > 0

  .createMyTable(jaspResults, dataset, options, ready)
  .createMyPlot(jaspResults, dataset, options, ready)
}
```
