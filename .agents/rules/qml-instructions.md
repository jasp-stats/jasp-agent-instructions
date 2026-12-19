---
paths:
  - "**/inst/qml/*.qml"
---

# QML Forms

Read [module architecture](jasp-module-architecture.md) first: how the names of controls become options in R. The [QML guide](https://github.com/jasp-stats/jasp-desktop/blob/development/Docs/development/jasp-qml-guide.md) lists every control with its properties. Look there before you build something of your own.

**Check the syntax after every edit** with `qmllint inst/qml/<file>.qml`. Warnings about imports and unknown types such as `JASP.Controls` are normal. An `Error: ... [syntax]` is not.

## 1) Basics

- **Imports** have no version numbers. Add others, such as `QtQuick.Layouts`, only if you use them.
  ```qml
  import QtQuick
  import JASP
  import JASP.Controls
  ```
- **The root is a `Form`**, usually with a `VariablesForm` first and the options below it.
- **Bind properties** instead of changing them from code, and refer to other controls by `id`: `enabled: show.checked || useAlt.checked`.
- **Names are stored in `.jasp` files.** Do not rename a released option. If you must, add an upgrade.
- **What the form shows is what R computes.** If a setting does not apply in some configuration (e.g., z-tests with a cluster variable), restrict the form, so that the choice cannot be made, and upgrade saved files that have it.
- **Text:** every string that users see is in `qsTr("...")`. Non-Latin characters are written as `\uXXXX`, not as HTML entities.
- **`info:`** describes every control in a sentence or two. It becomes the tooltip, the help of the analysis and the documentation of its R wrapper.
- **Reused parts** belong in a component in a file of their own. Do not copy them into each form because `analysisOptions()` does not find them there.

## 2) Input Validation

Use the properties of the fields:

- **Numeric fields** (`DoubleField`, `IntegerField`): set `min`, `max`, and `inclusive` (`JASP.MinMax` by default, `JASP.MinOnly`, `JASP.MaxOnly`, `JASP.None`), `decimals` (for doubles), and allow negatives only when needed. Use `fieldWidth` for compact UI.
- **Percent & CI** (`PercentField`, `CIField`): the user sees and you set percentages (`defaultValue: 95`), R gets a proportion (`0.95`).
- **Slider:** set `min`, `max`, `decimals`; prefer horizontal sliders unless space constrained.
- **FormulaField:** accepts R-style expressions; constrain with `min`, `max`, `inclusive`; use `multiple: true` only when arrays are intended. Read via `realValue` / `realValues`.
- **TableView:** for mixed types, define validators and override `getValidator(col,row)`; optionally specify `itemTypePerRow/Column`.
- **Variables lists:** enforce data types via `allowedColumns` (any of `"scale"`, `"ordinal"`, `"nominal"`, `"currency"`, `"date"`, `"datetime"`) and `singleVariable: true` where appropriate. `minLevels`, `maxLevels` and `minNumericLevels` restrict the number of distinct values.

## 3) Main Custom Components

### General input
- **CheckBox** — `name`, `label`, `checked`, `childrenOnSameRow`, `columns` (nested controls auto-enable/disable).
- **RadioButtonGroup / RadioButton** — group has `name`, `title`, `radioButtonsOnSameRow`, `columns`; each button has `value`, `label`, `checked`; can contain nested controls per choice.
- **DropDown** — `name`, `label`, `values` (array or `{label, value}`), or `source`; selection via `startValue` / `currentValue`; `addEmptyValue`, `placeHolderText`.
- **Slider** — `name`, `label`, `value`, `min`, `max`, `decimals`.
- **DoubleField / IntegerField** — `label`, `defaultValue`, `min`, `max`, `inclusive`, (`decimals` for DoubleField).
- **PercentField / CIField** — percent-specific shorthand; defaults appropriate for CIs.
- **TextField** — `defaultValue` or `placeholderText` (mutually exclusive), `afterLabel`, `fieldWidth`.
- **FormulaField** — adds `realValue`, `min/max`, `inclusive`, `multiple`, `realValues`.
- **TextArea** — `title`, `text`, `textType` (e.g., R code / JAGS / Lavaan / Model / Source), `separator(s)`, `applyScriptInfo` (submit with **Ctrl+Enter**).

### Variable specification
- **AvailableVariablesList** — `name`, `label`, **rich `source`** (other lists, levels, filters, `rSource`, combinations), or `values`; `width`, `count` (read-only).
- **AssignedVariablesList** — `name`, `label`, `allowedColumns`, `singleVariable`, `maxRows`, `listViewType` (e.g., `Interaction`), optional `rowComponent` (+ `rowComponentTitle`), `optionKey`, `count`.
- **FactorLevelList** — define RM factors/levels: `factorName`, `levelName`, `minFactors`, `minLevels`, `width`, `height`. Paired with an `AssignedRepeatedMeasuresCells` list, whose `source` is the factor list.
- **FactorsForm** — several models with their terms (e.g., the blocks of a regression).
- **Several datasets** — with `dataSetSelectionOption` on an `AvailableVariablesList`, the user can choose the dataset of that list. R then gets its data differently, see [jasp-module-architecture.md](jasp-module-architecture.md).

### Complex composition
- **ComponentsList** — templated rows of controls from a `source` or `values`; `titles`, `rowComponent`, manual rows via `addItemManually`, bounds via `minimumItems` / `maximumItems`, collected under `optionKey`.
- **TabView** — `ComponentsList` rendered as tabs.
- **InputListView** — user adds rows via an input field; `title`, `placeHolder`, `defaultValues`, `minRows`, `inputComponent` (Text/Double/Integer), optional `rowComponent`, `optionKey`.
- **TableView** — `name`, `modelType` (`MultinomialChi2Model`, `JAGSDataInputModel`, `FilteredDataEntryModel`, `CustomContrasts`), `itemType` or per-row/column types, `source`; may override `getColHeaderText`, `getRowHeaderText`, `getDefaultValue`, `getValidator`.

### Grouping & structure
- **Group** — logical block with `title`, `columns`. Nest options inside.
- **Section** — collapsible panel for advanced options; `title`, `columns`. Use for lower-priority / expert settings.

### Ready-made controls
Use these instead of your own version, so that all modules look and behave alike: `SetSeed` (options `setSeed`, `seed`; in R `jaspBase::.setSeedJASP(options)`), `BayesFactorType` (`bayesFactorType`), `ColorPalette`, `ContrastsList`, `CustomContrastsTableView`, `SimpleTableView`, `FileSelector`.

## 4) Style & UX Conventions

- **Titles & labels:** Title Case for section/group titles; concise labels; every visible string uses `qsTr()`. Title and label say what the control does, in full words.
- **Option names** are the arguments of the R syntax, so people read and type them. Follow the [option name guide](https://github.com/jasp-stats/jasp-desktop/blob/development/Docs/development/guide-option-names.md) and check its list of common names first (`ci`, `ciLevel`, `se`, `dependent`, `fixedFactors`, `covariates`, `alternative` with `twoSided`/`greater`/`less`, `effectSize`, `bootstrapSamples`, ...):
  - camelCase, and abbreviations as one word: `marginalMeanCi`, `qqPlot`.
  - Nouns that match the label, without verbs: `errorBar`, not `displayErrorBars`.
  - Singular, unless the option holds several values: `variables`.
  - Children and options of a `Section` start with the name of the parent: `errorBar`, `errorBarType`, `errorBarCiLevel`. Options inside a `TabView` or `ComponentsList` do not, because R gets them nested.
  - The values of `RadioButton` and `DropDown` follow the same rules.
  - `data` and `formula` are reserved.
- **Consistency:** Prefer the provided JASP controls over ad-hoc QML; nest subordinate options inside the control that enables them (e.g., a `CheckBox` containing its dependent fields).
- **Two-column rhythm:** Let the grid flow naturally; use `rowSpan/columnSpan` to avoid awkward gaps; avoid long single-column scrollers.
- **Defaults & placeholders:** Prefer meaningful `defaultValue`; use `placeholderText` only when input is optional. Don't set both.
- **Dropdowns:** Use `{label, value}` pairs when R-side value differs; add an explicit empty choice with `addEmptyValue` if "no selection" is valid. Preserve dynamic `DropDown.values` when they express the intended GUI; use `enabledOptions` only for intended disabled choices, not to expose tooling defaults.
- **Changing dropdown values:** When another control changes a DropDown's `values`, JASP keeps the current value if it is still listed, otherwise selects `startValue` if listed, otherwise the first entry. Whether undoing that change (e.g., unticking the checkbox) should restore the earlier choice depends on the analysis; ask the maintainer. If a reset is wanted, set `currentValue` in the toggle's `onClicked`, which fires only on user clicks, not when a saved file loads.
- **Advanced options:** Tuck rare/expert settings into a `Section` titled "Advanced Options".
- **Layout:** Indent with tabs (width 4). Put each brace and each property on its own line, and align the values. Rows of similar short controls may stay on one line each, with aligned properties. See the [style example](https://github.com/jasp-stats/jasp-desktop/blob/development/Docs/development/jasp-qml-style-example.qml).

## 5) Quick Patterns

A checkbox with dependent fields, which it switches on and off by itself:

```qml
CheckBox
{
	name:				"ci"
	label:				qsTr("Confidence interval")
	info:				qsTr("Adds confidence intervals of the estimates to the table.")
	childrenOnSameRow:	true

	CIField
	{
		name:	"ciLevel"
	}
}
```

A control that depends on another one elsewhere in the form:

```qml
DoubleField
{
	name:			"effectSizePriorScale"
	label:			qsTr("Prior scale")
	defaultValue:	0.707
	min:			0
	inclusive:		JASP.None
	enabled:		effectSize.checked // the id of the CheckBox
}
```

A choice:

```qml
RadioButtonGroup
{
	name:	"alternative"
	title:	qsTr("Alternative Hypothesis")

	RadioButton { value: "twoSided";	label: qsTr("Two-sided");	checked: true	}
	RadioButton { value: "greater";		label: qsTr("Greater")						}
	RadioButton { value: "less";		label: qsTr("Less")							}
}
```

Variables:

```qml
VariablesForm
{
	AvailableVariablesList
	{
		name:	"allVariables"
	}

	AssignedVariablesList
	{
		name:			"dependent"
		title:			qsTr("Dependent Variable")
		info:			qsTr("The outcome variable.")
		allowedColumns:	["scale"]
		singleVariable:	true
	}
}
```
