---
paths:
  - "**/R/*.R"
---

# JASP Plot Building Patterns

How to create and configure plots in jaspResults.

For dependency mechanics see [jasp-dependency-management.md](jasp-dependency-management.md).
For testing plots see [testing-instructions.md](testing-instructions.md) (`expect_equal_plots`).

---

## 1) Simple Plot

```r
.myPlot <- function(jaspResults, options) {

  if (!is.null(jaspResults[["myPlot"]]))
    return()

  fit <- .extractFit(jaspResults, options)
  if (is.null(fit) || jaspBase::isTryError(fit[[1]]))
    return()

  myPlot <- createJaspPlot(
    title  = gettext("My Plot"),
    width  = 400,
    height = 320
  )
  myPlot$position <- 5
  myPlot$dependOn(c(.baseDependencies, "plotSpecificOption"))
  jaspResults[["myPlot"]] <- myPlot

  # Pretty axis breaks, with the limits at the outer breaks
  xBreaks <- jaspGraphs::getPrettyAxisBreaks(plotData$x)
  yBreaks <- jaspGraphs::getPrettyAxisBreaks(plotData$y)

  # Plot frame: b = bottom, l = left, t = top, r = right
  plotObj <- ggplot2::ggplot(plotData, ggplot2::aes(x = x, y = y)) +
    jaspGraphs::geom_point() +
    ggplot2::scale_x_continuous(name = gettext("Predictor"), breaks = xBreaks, limits = range(xBreaks)) +
    ggplot2::scale_y_continuous(name = gettext("Outcome"),   breaks = yBreaks, limits = range(yBreaks)) +
    jaspGraphs::geom_rangeframe(sides = "bl") +
    jaspGraphs::themeJaspRaw()

  myPlot$plotObject <- plotObj
}
```

Look for a ready-made plot in jaspGraphs first: `plotQQnorm()`, `jaspHistogram()`, `JASPScatterPlot()`, `ggMatrixPlot()`, `PlotPriorAndPosterior()`, `PlotRobustnessSequential()`, `descriptivesPlot()`. Discrete colours: `jaspGraphs::scale_JASPcolor_discrete()`, `scale_JASPfill_discrete()`.

### Plot recipes

A ggplot object is saved in the `.jasp` file with its data and environment, which can be large. Where the plot comes from one function in a package, newer modules store only the call:

```r
myPlot$plotObject <- jaspGraphs::createJaspPlotRecipe(
  "jaspGraphs::plotQQnorm",          # or a function of the module: "jaspMyModule:::.myPlotFun"
  list(residuals = residuals, ablineColor = "darkred")
)
```

- The function must be in a package namespace, not a local one. Its arguments must be plain data: no functions, environments or fitted models.
- JASP calls the function again when it draws the plot, so it must not depend on anything but its arguments, such as random numbers.
- This needs jaspGraphs and jaspBase versions that know recipes. Check that `renv.lock` has them, or that the module uses recipes already.

---

## 2) Plot with Error Handling

Wrap plot construction in `try()` and display the error on the plot element:

```r
plotOut <- try(.makePlot(fit, options))

myPlot <- createJaspPlot(title = gettext("My Plot"), width = w, height = h)
myPlot$dependOn(dependencies)
jaspResults[["myPlot"]] <- myPlot

if (jaspBase::isTryError(plotOut)) {
  myPlot$setError(jaspBase::.extractErrorMessage(plotOut))
  return()
}

myPlot$plotObject <- plotOut
```

---

## 3) Composite Plot (jaspGraphsPlot)

For plots with multiple panels (e.g., a left annotation panel + right data panel):

```r
plotObj <- jaspGraphs:::jaspGraphsPlot$new(
  subplots = list(leftPanel, rightPanel),
  layout   = matrix(1:2, ncol = 2),
  heights  = 1,
  widths   = c(0.4, 0.6)
)
myPlot$plotObject <- plotObj
```

In tests, each subplot gets its own SVG snapshot: `"name-subplot-1"`, `"name-subplot-2"`.

---

## 4) Per-Group Plot Pattern

When a single fit produces a single plot, but multiple groups produce a container of plots:

```r
if (options[["groupingVariable"]] == "") {
  # Single plot, attach directly
  plot <- .makePlotFun(fit[[1]], options)
  plot$title <- gettext("My Plot")
  plot$dependOn(dependencies)
  jaspResults[["myPlot"]] <- plot

} else {
  # Container with one plot per group
  container <- createJaspContainer()
  container$title <- gettext("My Plot")
  container$dependOn(dependencies)
  jaspResults[["myPlot"]] <- container

  for (i in seq_along(fit)) {
    container[[names(fit)[i]]]          <- .makePlotFun(fit[[i]], options)
    container[[names(fit)[i]]]$title    <- gettextf("Group: %1$s", attr(fit[[i]], "group"))
    container[[names(fit)[i]]]$position <- i
  }
}
```

---

## 5) Separate-Plots-by-Variable Pattern

When a variable creates multiple faceted plots:

```r
if (length(options[["separatePlots"]]) > 0) {
  container <- createJaspContainer()
  for (i in seq_along(levels)) {
    tempPlot <- createJaspPlot(title = levels[i], width = w, height = h)
    tempPlot$position <- i
    tempPlot$plotObject <- makePlot(data[data$facet == levels[i], ])
    container[[paste0("plot", i)]] <- tempPlot
  }
} else {
  plot <- createJaspPlot(width = w, height = h)
  plot$plotObject <- makePlot(data)
}
```

---

## 6) Plot and Axis Titles

- Plot titles (`createJaspPlot(title = ...)`) must be character strings. `expression()` and call objects fail JSON serialization (`No method asJSON S3 class: expression`).
- Axis labels may be a single `expression()`. A call object of length > 1, such as a raw `bquote()` result or a label taken from another package's output (e.g., metafor `profile()` returns `sigma[1]^2 ~ "Value"`), errors during plot conversion (`if (robust_nchar(axisTitleText) > 0)`: "the condition has length > 1"). Convert such labels to plain Unicode text (`"σ₁² Value"`) or a single `expression()`.
