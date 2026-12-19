---
paths:
  - "**/inst/qml/*.qml"
---

# QML Forms

Consult the [QML guide](https://github.com/jasp-stats/jasp-desktop/blob/development/Docs/development/jasp-qml-guide.md) for controls and properties. Follow adjacent forms for examples.

If `qmllint` is on `PATH`, run `qmllint inst/qml/<file>.qml` after edits. Fix syntax errors (`[syntax]`). Missing imports and unknown JASP types are common when the JASP import paths are unavailable. If `qmllint` is unavailable, skip linting and mention it in the test report.

## Basics

- **Imports** have no version numbers. Add others, such as `QtQuick.Layouts`, only if you use them.
  ```qml
  import QtQuick
  import JASP
  import JASP.Controls
  ```
- **The root is a `Form`**, usually with a `VariablesForm` first and the options below it.
- **Bind properties** instead of changing them from code, and refer to other controls by `id`: `enabled: show.checked || useAlt.checked`.
- Before changing released options, check [saved-file compatibility](../../.agents/guides/registration-and-upgrades.md#upgrades).
- Disable or hide invalid choices in the form. Never silently substitute another method in R.
- Wrap visible text in `qsTr()`. Write non-Latin characters as `\uXXXX`.
- Give every control an `info` description for tooltips, help and R wrapper documentation.
- Extract shared controls into reusable components.

## Input validation

- Set `min`, `max` and `inclusive` on numeric fields and `decimals` on doubles. Use `JASP.MinMax`, `JASP.MinOnly`, `JASP.MaxOnly` or `JASP.None` for bounds.
- Set `PercentField` and `CIField` defaults in percentages (`95`). R receives proportions (`0.95`).
- Constrain `FormulaField` expressions and read `realValue` or, with `multiple: true`, `realValues`.
- For mixed `TableView` columns, override `getValidator(col, row)`.
- Set `allowedColumns` and, as needed, `singleVariable`, `minLevels`, `maxLevels` and `minNumericLevels`.

## Controls

- Reuse `SetSeed` (options `setSeed`, `seed`; in R `jaspBase::.setSeedJASP(options)`), `BayesFactorType` (`bayesFactorType`), `ColorPalette`, `ContrastsList`, `CustomContrastsTableView`, `SimpleTableView`, `FileSelector`.
- Pair `FactorLevelList` with `AssignedRepeatedMeasuresCells` using the factor list as its `source`. Use `FactorsForm` for multiple models.
- Use `ComponentsList` or `TabView` for repeated sets of controls. For several datasets see `dataSetSelectionOption` in [module architecture](jasp-module-architecture.md#options).

## Style and behaviour

- Use Title Case for section and group titles. Keep labels short and descriptive.
- **Option names** are the arguments of the R syntax, so people read and type them. Follow the [option name guide](https://github.com/jasp-stats/jasp-desktop/blob/development/Docs/development/guide-option-names.md) and check its list of common names first.
  - camelCase, and abbreviations as one word: `marginalMeanCi`, `qqPlot`.
  - Nouns that match the label, without verbs: `errorBar`, not `displayErrorBars`.
  - Singular, unless the option holds several values: `variables`.
  - Children and options of a `Section` start with the name of the parent: `errorBar`, `errorBarType`, `errorBarCiLevel`. Options inside a `TabView` or `ComponentsList` do not, because R gets them nested.
  - The values of `RadioButton` and `DropDown` follow the same rules.
  - `data` and `formula` are reserved.
- Nest subordinate options inside the control that enables them.
- Use `rowSpan` and `columnSpan` to avoid gaps. Group advanced settings in an “Advanced Options” section.
- Choose either `defaultValue` or, for optional input, `placeholderText`.
- Use `{label, value}` when a dropdown label differs from the R value. Set `addEmptyValue` if no selection is valid.
- Keep dynamic `values` for choices that disappear. Use `enabledOptions` for choices that stay visible but disabled.
- When `values` changes, JASP keeps the selection if available, then tries `startValue`, then the first entry. Ask the maintainer whether undoing the change should restore the previous choice. For a deliberate reset, set `currentValue` in the toggle's `onClicked` so loading a saved file leaves it alone.
- **Layout:** Indent with tabs (width 4). Put each brace and each property on its own line, and align the values. Rows of similar short controls may stay on one line each, with aligned properties. See the [style example](https://github.com/jasp-stats/jasp-desktop/blob/development/Docs/development/jasp-qml-style-example.qml).
