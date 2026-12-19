---
paths:
  - "**/R/*.R"
  - "**/inst/qml/*.qml"
  - "**/inst/*.qml"
---

# Module Architecture

How the QML form, JASP and R work together.

## 1) An Analysis Runs Again and Again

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

How this works in detail: [jasp-dependencies-and-state.md](../guides/jasp-dependencies-and-state.md).

| Create with | For | Guide |
|-------------|-----|-------|
| `createJaspTable()` | Tables | [jasp-tables.md](../guides/jasp-tables.md) |
| `createJaspPlot()` | Plots | [jasp-plots.md](../guides/jasp-plots.md) |
| `createJaspHtml()` | Text | [jasp-containers-and-errors.md](../guides/jasp-containers-and-errors.md) |
| `createJaspContainer()` | A section that groups elements | the same |
| `createJaspState()` | Any R object, not displayed | [jasp-dependencies-and-state.md](../guides/jasp-dependencies-and-state.md) |

Elements are shown in the order of their `$position`, lowest first, also within a container.

## 2) Options

The `name` of a QML control is the key in `options`, for all controls at the same level, however they are nested in the form:

```qml
CheckBox
{
	name:	"ci"			// options[["ci"]] is TRUE or FALSE

	CIField
	{
		name:	"ciLevel"	// options[["ciLevel"]] is 0.95
	}
}
```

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

## 3) Structure of the R Code

```r
MyAnalysis <- function(jaspResults, dataset, options) {     # the func of Description.qml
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

## 4) Registration

**`inst/Description.qml`** lists the analyses:

```qml
Analysis
{
	title:	qsTr("My Analysis")
	func:	"MyAnalysis"		// exactly the name of the R function
	qml:	"MyAnalysis.qml"	// in inst/qml/; the default is func + ".qml"
}
```

`requiresData`, `preloadData` and `hasWrappers` hold for all analyses. An `Analysis` can override the first two. Name, version and author of the module come from `DESCRIPTION`. See [module structure](https://github.com/jasp-stats/jasp-desktop/blob/development/Docs/development/jasp-module-structure.md).

**Wrappers.** With `hasWrappers: true`, JASP calls `MyAnalysisInternal()`: write that function. `MyAnalysis()` is the wrapper for R syntax, in `R/MyAnalysisWrapper.R` or a similar name. CI generates it from the form. Never edit it.

**`NAMESPACE`** exports every analysis, with wrappers both `MyAnalysis` and `MyAnalysisInternal`. If its first line is `# Generated by roxygen2`, put `#' @export` above the function, run `roxygen2::roxygenise()`, and check that the exports of the wrappers are still there. Otherwise add the `export()` lines by hand.

## 5) `inst/Upgrades.qml`

When you rename an option, a value of a `RadioButton` or `DropDown`, or an analysis that was released, add an upgrade, so that saved `.jasp` files still work. Unreleased analyses need none.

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
