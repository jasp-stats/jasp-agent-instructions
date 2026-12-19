---
paths:
  - "**/R/*.R"
---

# R Code

Read [module architecture](jasp-module-architecture.md) first: how the form, JASP and R work together.

## 1) Options and Data

- Read options with `options[["name"]]`, which does not match partially. Their names are fixed by the form. No defaults, aliases or fallbacks in R.
- Never override a visible choice of the user in R, e.g., computing a t-test while the form says z. Restrict the form instead, and upgrade saved files.
- A control that is hidden or disabled still sends its last value. Check that the option applies before you use it, and skip it quietly otherwise.
- Read only the columns that you need.

**Validate** the `dataset`, and text that users type (`TextField`, `FormulaField`). Everything else is validated by the form.

```r
.hasErrors(
  dataset,
  type                 = c("factorLevels", "observations", "variance", "infinity"),
  factorLevels.target  = options[["group"]],
  factorLevels.amount  = "< 2",
  observations.target  = options[["dependent"]],
  observations.amount  = "< 2",
  exitAnalysisIfErrors = TRUE
)
```

This stops the analysis with a clear message. Without `exitAnalysisIfErrors = TRUE` it returns the errors. Other checks: `missingValues`, `negativeValues`, `limits` (`limits.min`, `limits.max`), `varCovData` (positive definite), `modelInteractions` (lower-order terms exist). For checks of your own, use `.quitAnalysis(gettext("..."))`.

**Errors while computing:** catch them with `try()` and show them on the element with `$setError()`, see [containers and errors](../guides/jasp-containers-and-errors.md). An assumption that is violated for one value belongs in a footnote.

## 2) Helpers in jaspBase

Use them instead of your own:

| Helper | Use |
|--------|-----|
| `x <- container[["key"]] %setOrRetrieve% createJaspTable(...)` | Get an element, or make and attach it. With `createJaspState(object)` on the right it returns the object |
| `.setSeedJASP(options)` | Sets the seed of the `SetSeed` control |
| `excludeNaListwise(dataset, columns)` | Listwise deletion |
| `createMixedColumn(values, types)`, `createMixedRow(value, type)` | Cells of different types in one table column |
| `isTryError()`, `.extractErrorMessage()` | Errors of `try()` |

In modules whose `NAMESPACE` has `import(jaspBase)`, they and the `createJasp*()` functions need no `jaspBase::`.

All elements take `$position`, `$dependOn()`, `$addCitation()` and `$info` (help for the output). You can also give `dependencies` and `position` when you create them: `createJaspTable(title, dependencies = c("a", "b"), position = 1)`.

## 3) Text

All text that users see goes through `gettext()`, or `gettextf()` with `%1$s`, `%2$s`, ... for values. A percent sign in `gettextf()` is `%%`. Non-ASCII characters are written as `\u03C9`. Anything beyond that: [translation.md](../guides/translation.md).

An error message says what is wrong and what the user can do, with the names and numbers: `gettextf("Number of factor levels is %1$s in %2$s", levels, variable)`.

## 4) Style

Follow the [R style guide](https://github.com/jasp-stats/jasp-desktop/blob/development/Docs/development/r-style-guide.md) and the code around yours:

- Two spaces, at most 120 characters per line, `<-` for assignment, camelCase names.
- An opening brace stays on the line of its statement. Leave out braces around a single statement.
- `return()` is explicit in the branches of an `if`.
- Align related assignments at the arrow, and arguments on separate lines at the equals sign.
- **Never `library()` or `require()`**: write `package::function()`.
- Helpers start with a dot: `.computeModel()`, `.summaryTable()`.
- Keep the keys in `jaspResults[["..."]]` stable. Tests use them.
- Short functions, no global state, no printing and no files.
- New files start with the copyright notice of the other files. Mark to-dos as `# TODO(username) ...`.
