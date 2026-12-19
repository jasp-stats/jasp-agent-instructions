# Containers, HTML Output and Errors

## Containers

A container groups elements in a section that the user can collapse. Its dependencies hold for everything in it. When several functions add to the same container, get it with one helper:

```r
.extractSummaryContainer <- function(jaspResults) {
  if (!is.null(jaspResults[["summary"]]))
    return(jaspResults[["summary"]])

  container <- createJaspContainer(gettext("Summary"))
  container$dependOn(.modelDeps)
  container$position <- 1
  jaspResults[["summary"]] <- container

  return(container)
}
```

In short:

```r
container <- jaspResults[["summary"]] %setOrRetrieve%
  createJaspContainer(gettext("Summary"), dependencies = .modelDeps, position = 1)
```

Containers can contain containers, e.g., one per variable.

## HTML output

```r
code <- createJaspHtml(title = gettext("R Code"), text = "<pre><code>rma(yi = es, sei = se)</code></pre>")
code$dependOn(c(.modelDeps, "showCode"))
code$position <- 99
jaspResults[["rCode"]] <- code
```

## Errors

Invalid data stop the analysis before it computes anything: `.hasErrors()` and `.quitAnalysis()`, see [R code](../rules/r-instructions.md). Errors while computing are shown where the output would be:

- **Attach the element first, then set the error.** The user then sees the empty table with the message. Otherwise the output is just missing.
  ```r
  jaspResults[["table"]] <- table
  if (jaspBase::isTryError(fit)) {
    table$setError(jaspBase::.extractErrorMessage(fit))
    return()
  }
  ```
- **Everything in a container fails:** `container$setError(message)` shows the message once, on the first element, and marks all others. The functions that fill it make their empty elements and then stop: `if (container$getError()) return()`.
- **Only some groups fail:** show the results of the others, leave the cells of the failed ones empty, and say why in a footnote:
  ```r
  for (fit in Filter(jaspBase::isTryError, fits))
    table$addFootnote(gettextf("The model for group '%1$s' failed: %2$s", attr(fit, "group"), jaspBase::.extractErrorMessage(fit)),
                      symbol = gettext("Error:"))
  ```
