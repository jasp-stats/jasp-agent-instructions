---
paths:
  - "**/R/*.R"
  - "**/inst/qml/*.qml"
---

# JASP Module Architecture

How QML, JASP Desktop, and R interact. This explains *why* the patterns in the other rule files exist.

For dependency details see [jasp-dependency-management.md](jasp-dependency-management.md).
For state/caching see [jasp-state-management.md](jasp-state-management.md).
For R coding patterns see [jasp-tables.md](jasp-tables.md), [jasp-plots.md](jasp-plots.md), [jasp-containers-and-errors.md](jasp-containers-and-errors.md).
For serialized output format see [jasp-output-structure.md](jasp-output-structure.md).

---

## 1) The Reactive Loop

```
User changes option in QML GUI
        │
        ▼
JASP Desktop collects ALL current option values into a flat named list
        │
        ▼
Desktop calls: AnalysisName(jaspResults, dataset, options)
        │                      │          │         │
        │                      │          │         └─ named list of ALL QML option values
        │                      │          └─ data.frame loaded from the active dataset
        │                      └─ PERSISTENT container surviving across invocations
        │
        ▼
R function builds/updates output in jaspResults
        │
        ▼
Desktop reads jaspResults and renders tables/plots/text in the GUI
```

**Key insight:** Every time the user changes *anything* in the QML interface, Desktop calls the R analysis function again with a fresh `options` list but the **same** `jaspResults` object. This is why:

1. Every builder checks `if (!is.null(jaspResults[["key"]])) return()` -- skip if output already exists and dependencies haven't changed.
2. `$dependOn()` tells Desktop which option changes should invalidate (NULL out) an element. See [jasp-dependency-management.md](jasp-dependency-management.md).
3. `createJaspState()` caches expensive computations so they survive across invocations. See [jasp-state-management.md](jasp-state-management.md).

---

## 2) jaspResults: The Persistent Bridge

`jaspResults` is an R6 object (`jaspResultsR` in jaspBase, around a C++ object) that persists between R invocations for the same analysis instance. It is NOT recreated each time.

### Element lifecycle

```
1. Element does not exist          → builder creates it, attaches to jaspResults
2. Options change, deps NOT hit    → element survives, builder returns early
3. Options change, deps ARE hit    → Desktop NULLs the element before calling R
                                     → builder sees NULL, recreates it
4. User removes the analysis       → jaspResults is destroyed entirely
```

### What can live in jaspResults

| Create function | Purpose | Displayed? |
|----------------|---------|------------|
| `createJaspTable()` | Tabular output | Yes |
| `createJaspPlot()` | Plot output | Yes |
| `createJaspHtml()` | Raw HTML/text | Yes |
| `createJaspContainer()` | Groups children | Yes (collapsible section) |
| `createJaspState()` | Cache arbitrary R objects | **No** (invisible to user) |

All five support `$dependOn()`. All five can be stored in jaspResults or nested inside a container.

### Display ordering

Every element has `$position` (integer). Lower = higher on page. Children within a container also have positions.

---

## 3) Options: The Flat Named List

### QML name → R options key

Every QML control has a `name:` property. Desktop flattens ALL controls into a single named list regardless of QML nesting:

```qml
CheckBox
{
	name:	"ci"			// options[["ci"]] = TRUE/FALSE

	CIField
	{
		name:	"ciLevel"	// options[["ciLevel"]] = 0.95
	}
}
```

Both `ci` and `ciLevel` appear at the top level of `options`. QML nesting controls UI visibility/enabling but does NOT create nested R structures. The exceptions are `ComponentsList`, `TabView` and similar lists: they give a list with one named list per row.

### Strict option contract

The QML `name:` value is the backend API. R must read the current QML names directly and every R-read option must be present in the QML-derived options list.

- Do not add R-side option normalizers, old-name aliases, compatibility maps, or backup defaults for missing GUI options in unreleased work. Missing options should fail so the QML/R mismatch is fixed.
- Do not use `isTRUE(options[["flag"]])` for checkbox options; use `if (options[["flag"]])` so missing keys are not silently treated as `FALSE`.
- Put defaults in QML controls, not in R fallback code. R validation should target `dataset`, `TextField`, and `FormulaField` inputs, not ordinary GUI option defaults.
- Keep `$dependOn()` vectors in current QML names. After renaming options, audit R reads and dependency vectors against `inst/qml/*.qml`.
- Verify every R-read option exists in the QML source that Desktop loads, including imported components. If `jaspTools::analysisOptions()` misses imported components or dynamic values, use a source-aware audit or explicit GUI-equivalent test options; do not inline components, flatten QML, or add R defaults solely for tooling.
- Use `Upgrades.qml` only when preserving compatibility for released analyses with existing saved files. Do not add compatibility layers for new unreleased analyses unless explicitly requested.

### QML control → R value type

| QML control | R type | Example value |
|-------------|--------|---------------|
| `CheckBox` | logical | `TRUE` / `FALSE` |
| `DropDown` | character | `"restrictedML"` |
| `RadioButtonGroup` | character | `"estimated"` (selected button's `value:`) |
| `AssignedVariablesList` | character | `"myColumn"` (single) or `c("a","b")` (multi) |
| `DoubleField` | numeric | `0.95` |
| `IntegerField` | integer | `1000L` |
| `TextField` | character | `"user text"` |
| `CIField` | numeric | `0.95` (the user sees 95%) |
| `PercentField` | numeric | `0.95` (the user sees 95%) |

### Empty/unset variable slots

When no variable is assigned to an `AssignedVariablesList` with `singleVariable: true`, the value is `""` (empty string):

```r
if (options[["dependentVariable"]] != "") { ... }
```

For multi-variable lists, check `length(options[["variables"]]) > 0`.

### Column encoding

JASP encodes column names (e.g., `JASPColumn_D1_F0_0_Encoded`), in `dataset` and in `options` alike, so `dataset[[options[["dependent"]]]]` works. Never write or parse such a name yourself.

Results are decoded by JASP: titles, table cells, footnotes, axis titles. Decode by hand, with `jaspBase::decodeColNames()`, only where the length or the order of the real name matters, such as tick labels, and as late as possible.

### Column types

`dataset` holds each selected column in the type the user chose for that option, out of the `allowedColumns` of the control: `scale` as numeric, `ordinal` as ordered factor, `nominal` as factor, `date` as `Date`, `datetime` as `POSIXct`, `currency` as numeric (`jaspBase::jaspGetColumnFormat()` gives the currency). `options[["dependent.types"]]` has the chosen type. Do not convert columns in R that the QML can restrict.

With `preloadData: false` in `Description.qml`, `dataset` is `NULL` and the analysis reads its data itself, e.g., with `jaspBase::readDataSetByVariableTypes(options, "dependent")`. `true` is the default; use it for new analyses.

### Several datasets

If a form uses `dataSetSelectionOption`, the analysis needs a fourth argument, `datasets`. `dataset` is then `NULL` and the `readDataSet*` functions stop with an error:

```r
MyAnalysis <- function(jaspResults, dataset, options, datasets) {
  key   <- tail(unlist(options[["dataSetA"]]), 1) # a list in JASP, a plain string in R syntax
  slice <- datasets[[key]]
  # ...
}
```

Test such an analysis in JASP itself: in headless R, variables from any dataset but the first do not match the column names of their slice (jaspSyntax 1.4.8).

Details: [multi-dataset analyses](https://github.com/jasp-stats/jasp-desktop/blob/development/Docs/development/multi-dataset-analyses.md).

---

## 4) Data Flow (Generic)

```
QML assigns variable names → options[["dependentVariable"]] = "score"
        │
        ▼
Desktop loads dataset with requested columns → dataset (data.frame)
        │
        ▼
Entry point: readiness check + data validation
    - Are required variables assigned?
    - .hasErrors(): infinity, observations, variance, etc.
        │
        ▼
Compute function: expensive model fitting, cached in state
    - Wrap in try() for error handling
    - Store result via createJaspState()
        │
        ▼
Builder functions: extract cached results, build output
    - Tables: define columns, build rows, setData()
    - Plots: build ggplot, assign to plotObject
    - Errors: attach element FIRST, then setError()
```

Builders should handle the "not ready" case gracefully -- create empty tables (column headers but no data) so the user sees the output structure before assigning variables.

---

## 5) The Entry Point → Common → Builder Pattern

### Three-layer architecture

```
Layer 1: Entry point (thin wrapper per analysis)
    MyAnalysis(jaspResults, dataset, options)
        - Sets dispatch flags if sharing code with other analyses
        - Validates data
        - Delegates to orchestrator

Layer 2: Orchestrator (flat sequence of builder calls)
    MyAnalysisCommon(jaspResults, dataset, options)
        - Calls .computeModel()                  # state
        - Calls .summaryTable()                  # table
        - Calls .coefficientsTable()             # table
        - Calls .mainPlot()                      # plot
        - Conditional sections based on options

Layer 3: Builders (idempotent, self-contained)
    .summaryTable(jaspResults, options)
        - Checks if output exists (return early if so)
        - Gets/creates container
        - Creates table, defines columns
        - Extracts cached results
        - Builds rows, sets data
```

### Multiple entry points sharing one orchestrator

When related analyses share logic, they set a dispatch flag and delegate:

```r
AnalysisVariantA <- function(jaspResults, dataset, options) {
  options[["variant"]] <- "A"
  if (.isReady(options)) {
    dataset <- .checkData(dataset, options)
    .checkErrors(dataset, options)
  }
  AnalysisCommon(jaspResults, dataset, options)
}

AnalysisVariantB <- function(jaspResults, dataset, options) {
  options[["variant"]] <- "B"
  # ... same pattern ...
  AnalysisCommon(jaspResults, dataset, options)
}
```

Builders branch on the flag:
```r
if (options[["variant"]] == "B")
  .additionalTable(jaspResults, options)
```

### The readiness check

Before model fitting, verify required inputs exist:

```r
.isReady <- function(options) {
  options[["dependentVariable"]] != "" && length(options[["covariates"]]) > 0
}
```

In the entry point:
```r
if (.isReady(options)) {
  dataset <- .checkData(dataset, options)
  .checkErrors(dataset, options)
}
AnalysisCommon(jaspResults, dataset, options)
```

---

## 6) Registration & Backward Compatibility

### Description.qml

Registers analyses with their R function names:
```qml
Analysis
{
	title:	qsTr("My Analysis")
	func:	"MyAnalysis"		// must match the R function name exactly (case-sensitive)
	qml:	"MyAnalysis.qml"	// in inst/qml/; the default is func + ".qml"
}
```

`requiresData`, `preloadData` and `hasWrappers` in `Description` hold for all analyses; `requiresData` and `preloadData` of an `Analysis` override them for that one. Name, version and author of the module come from `DESCRIPTION`. All fields: [module structure](https://github.com/jasp-stats/jasp-desktop/blob/development/Docs/development/jasp-module-structure.md).

### R wrappers

With `hasWrappers: true`, JASP calls `MyAnalysisInternal()`: write that function. `MyAnalysis()` is the wrapper for the R syntax, in `R/MyAnalysisWrapper.R` (or a similar name). It is generated from the QML form. Never edit it: change the form, and CI updates the wrapper and its help file on `master`.

### NAMESPACE

Every analysis must be exported, with wrappers both `MyAnalysis` and `MyAnalysisInternal`.

- First line `# Generated by roxygen2`: put `#' @export` above the function and run `roxygen2::roxygenise()`. Check that the exports of the wrappers are still there.
- Otherwise it is written by hand: add `export(MyAnalysisInternal)` and `export(MyAnalysis)`.

### Upgrades.qml

For released analyses, when renaming an option, a value of a `RadioButton` or `DropDown`, or an analysis, add a migration so old .jasp files load correctly. For unreleased analyses, do not add migration or compatibility layers unless explicitly requested; keep only the current QML/R names.
```qml
import QtQuick
import JASP.Module

Upgrades
{
	Upgrade
	{
		functionName:	"MyAnalysis"	// the func of Description.qml, without Internal
		fromVersion:	"0.98.3"
		toVersion:		"0.98.4"

		ChangeRename { from: "oldOptionName"; to: "newOptionName" }

		// A renamed value needs ChangeJS
		ChangeJS
		{
			name:		"alternative"
			jsFunction:	function(options)
			{
				switch(options["alternative"])
				{
					case "groupOneGreater":	return "greater";
					case "groupTwoGreater":	return "less";
					default:				return options["alternative"];
				}
			}
		}
	}
}
```

- **Versions** are those of the module. An upgrade is applied to files saved with `fromVersion` or older, so use the current `Version:` in `DESCRIPTION` of `master` as `fromVersion`, and the next patch version, which CI sets after the merge, as `toVersion`.
- Have only one `Upgrade` for the same `functionName` and `fromVersion`, and add your change to it if it exists. With two, neither is applied. JASP applies upgrades of later versions one after the other.
- Changes run in the order you write them. Others are `ChangeCopy`, `ChangeSetValue`, `ChangeRemove`, with an optional `condition`. `ChangeJS` is skipped if the option does not exist, unless you set `isNewOption: true`. See the [upgrade guide](https://github.com/jasp-stats/jasp-desktop/blob/development/Docs/development/jasp-upgrade-qml.md).
- Test it with a `.jasp` file saved by the old version: `jaspTools::runAnalysisFromJaspFile()` applies the upgrades. Compare the results, because headless R reports neither a skipped change nor a duplicate `Upgrade`.
