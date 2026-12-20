---
paths:
  - "**/R/*.R"
  - "**/inst/qml/*.qml"
  - "**/inst/*.qml"
---

# Module Architecture

## Execution

Whenever the user changes anything in the form, JASP calls the R function of the analysis again:

```r
MyAnalysis(jaspResults, dataset, options)
```

- `options` is new each time: a named list with the value of **every** control of the form.
- `dataset` has the columns that the user selected.
- `jaspResults` **stays the same object** between the runs of an analysis. It holds the output and cached results of earlier runs.

Before each call, JASP sets those elements of `jaspResults` to `NULL` whose dependencies changed. So every function that makes output

1. returns at once if its element exists: `if (!is.null(jaspResults[["key"]])) return()`;
2. names the options that the element depends on, with `$dependOn()`;
3. keeps slow computations in `createJaspState()`.

Elements are shown in the order of their `$position`, lowest first, also within a container. See [dependencies and state](../../.agents/guides/jasp-dependencies-and-state.md).

## Options

The QML `name` is the key in `options`. Nested controls normally stay at the same level in R. For example, a `ciLevel` field inside a `ci` checkbox gives separate `options[["ci"]]` and `options[["ciLevel"]]` entries.

Only `ComponentsList`, `TabView` and similar lists give a list with one named list per row.

| Control | Value in R |
|---------|------------|
| `CheckBox` | `TRUE`, `FALSE` |
| `DropDown`, `RadioButtonGroup` | the `value` of the choice, e.g., `"twoSided"` |
| `AssignedVariablesList` | names of columns. With `singleVariable: true` one name, `""` if empty; otherwise a vector, of length 0 if empty |
| `DoubleField`, `IntegerField` | number |
| `CIField`, `PercentField` | proportion: `0.95` for 95% |
| `TextField` | text |

**The form is the contract.** R reads exactly the names that the form has now:

- Put defaults into the form, never into R. Do not add aliases, normalization or fallbacks for options in R: a missing option must fail, so that the mismatch is found and fixed.
- `if (options[["flag"]])`, not `isTRUE(options[["flag"]])`, which hides a missing option.
- When you rename an option, change the form, all reads in R and all `$dependOn()`.
- If `jaspTools::analysisOptions()` does not see an option of an imported component, set it in the test. Do not change the form for the tool.

**Columns.** JASP encodes the names of columns in `dataset` and in `options` alike, e.g., `JASPColumn_D1_F0_0_Encoded`, so `dataset[[options[["dependent"]]]]` works. Never write or parse such a name. JASP decodes titles, cells, footnotes and axis titles by itself. Use `jaspBase::decodeColNames()` only where the length or order of the real name matters, such as tick labels.

**Types.** A column has the type that the user chose out of the `allowedColumns` of the control: `scale` is numeric, `ordinal` an ordered factor, `nominal` a factor, `date` a `Date`, `datetime` a `POSIXct`, `currency` numeric. `options[["dependent.types"]]` has the type. Restrict types in the form instead of converting in R.

**Loading data.** With `preloadData: false` in `Description.qml`, `dataset` is `NULL` and the analysis reads its data itself, e.g., with `jaspBase::readDataSetByVariableTypes(options, "dependent")`. The default is `true`. Use it for new analyses.

**Several datasets.** If the form uses `dataSetSelectionOption`, the function has a fourth argument, `datasets`, and `dataset` is `NULL`:

```r
key   <- tail(unlist(options[["dataSetA"]]), 1) # a list in JASP, a plain string in R syntax
slice <- datasets[[key]]
```

Test this in JASP: in headless R (jaspSyntax 1.4.8), only variables of the first dataset match the names of the columns. See [multi-dataset analyses](https://github.com/jasp-stats/jasp-desktop/blob/development/Docs/development/multi-dataset-analyses.md).

## R structure

```r
MyAnalysis <- function(jaspResults, dataset, options) {
  ready <- options[["dependent"]] != "" && length(options[["covariates"]]) > 0
  if (ready)
    .checkErrors(dataset, options)                          # .hasErrors()

  .computeModel(jaspResults, dataset, options, ready)       # slow, kept in a state
  .summaryTable(jaspResults, options, ready)                # one function per element
  .residualPlot(jaspResults, options, ready)
}
```

- The main function is a flat list of calls. Each function it calls makes one element, and can run any number of times.
- **Without the required variables**, make the tables with their columns but without data, so that the user sees what to expect.
- **Related analyses** share one function: each main function sets what differs, e.g., `options[["variant"]] <- "A"`, and calls the shared one.

## Registration and compatibility

With `hasWrappers: true`, implement `<func>Internal`. CI generates the R wrapper. See [registration and upgrades](../../.agents/guides/registration-and-upgrades.md) for exports, new analyses and changes affecting saved files.
