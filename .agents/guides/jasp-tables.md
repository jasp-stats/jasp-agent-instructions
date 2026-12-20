# Tables

```r
.summaryTable <- function(jaspResults, options, ready) {

  container <- .extractSummaryContainer(jaspResults)
  if (!is.null(container[["summaryTable"]]))
    return()

  # 1. Make the table and attach it, before anything can fail
  table <- createJaspTable(gettext("Model Summary"))
  table$position <- 1
  table$dependOn(c("ci", "ciLevel"))              # what the container does not have already
  container[["summaryTable"]] <- table

  # 2. Columns
  table$addColumnInfo(name = "term", type = "string", title = "")
  table$addColumnInfo(name = "est",  type = "number", title = gettext("Estimate"))
  table$addColumnInfo(name = "se",   type = "number", title = gettext("Standard Error"))
  if (options[["ci"]]) {
    overtitle <- gettextf("%s%% CI", 100 * options[["ciLevel"]])
    table$addColumnInfo(name = "lower", type = "number", title = gettext("Lower"), overtitle = overtitle)
    table$addColumnInfo(name = "upper", type = "number", title = gettext("Upper"), overtitle = overtitle)
  }
  table$addColumnInfo(name = "pval", type = "pvalue", title = "p")

  # 3. Without the variables, the user sees the empty table
  if (!ready)
    return()

  fit <- .extractFit(jaspResults)
  if (jaspBase::isTryError(fit)) {
    table$setError(jaspBase::.extractErrorMessage(fit))
    return()
  }

  # 4. Data and footnotes
  table$setData(.summaryRows(fit, options))
  table$addFootnote(gettext("Tests use the Knapp and Hartung adjustment."))
}
```

## Columns

| Type | For | `format` |
|------|-----|----------|
| `"string"` | Labels | |
| `"number"` | Numbers | `"sf:4;dp:3"` (4 significant digits, 3 decimals; the default), `"dp:2"`, `"dp:1;pc"` (proportion as percentage), `"monetary:EUR"` |
| `"integer"` | Counts, df | |
| `"pvalue"` | p-values | `"dp:3;p:.001"` (the default) |
| `"mixed"` | Cells of different types, made with `createMixedColumn()` | |

- **Pass numbers as numbers**, never after `round()` or `format()`. JASP formats them, and users choose the decimals.
- `combine = TRUE` merges neighbouring cells with the same value, e.g., the variable in the first column.
- `table$showSpecifiedColumnsOnly <- TRUE` hides columns of the data that you did not add.
- Columns that several tables share (CI, test statistics) belong in a helper that takes the table and the options.

## Rows

A function makes the rows of one fit, as a data.frame. For a failed fit it returns only the labels, so that the other cells stay empty:

```r
.summaryRow <- function(fit, options) {
  if (jaspBase::isTryError(fit))
    return(data.frame(term = gettext("Effect"), group = attr(fit, "group")))

  data.frame(term = gettext("Effect"), group = attr(fit, "group"), est = fit$beta[1], se = fit$se[1], pval = fit$pval[1])
}
```

`rbind()` fails when the columns differ, as they do here. Combine such rows with a helper that drops empty ones and fills missing columns with `NA`. Many modules have one already.

For slow rows, set `table$setExpectedSize(nRows)`, and add each as it is ready with `table$addRows(list(...))`.

## Footnotes

```r
table$addFootnote(gettext("Two observations were removed."))
table$addFootnote(message, symbol = gettext("Warning:"))
table$addFootnote(message, colNames = "est", rowNames = "rowLabel")   # marks a cell
```

## Layout

- If the user names an analysis as the example, use its layout: the same containers, tables and columns.
- A table of coefficients has the estimate, SE, CI, test statistic (with df for t-tests) and p-value.
- Parameters of one method only (e.g., a publication-bias coefficient) get a table of their own, not extra rows in a shared one.
