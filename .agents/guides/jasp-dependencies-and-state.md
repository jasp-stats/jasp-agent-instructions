# Dependencies and State

How output and cached computations survive between runs of an analysis, and when they are made again. Background: [module architecture](../rules/jasp-module-architecture.md).

You cannot test this with jaspTools: each run starts without earlier output. Use [JASP itself](../skills/test-in-jasp/SKILL.md): run the analysis, change one option, run it again and compare. Otherwise ask the user to check it.

## 1) `$dependOn()`

```r
table$dependOn(c("method", "ciLevel"))
```

When `options[["method"]]` or `options[["ciLevel"]]` changes, JASP sets this element to `NULL` before it calls R again. The check `if (!is.null(...)) return()` then lets the code make it again. Elements without a changed dependency stay as they are.

- **Every element needs its dependencies**, or is in a container that has them. An element without any is never updated.
- **Children inherit** the dependencies of their container. Put what all of them share on the container, and only the rest on the child.
- **A missing dependency** shows old results. Compare the options that the code reads, directly and in its helpers, with those in `$dependOn()`.
- **Too many dependencies** repeat slow computations for nothing.

Define shared sets once, at the top of the file:

```r
.baseDeps <- c("dependent", "covariates", "method")

container$dependOn(.baseDeps)
table$dependOn("ci")
```

They can depend on the kind of analysis: `fitState$dependOn(if (options[["variant"]] == "classical") .classicalDeps else .bayesianDeps)`.

### One element per variable

Remove only the plot of the variable that the user removed:

```r
for (variable in options[["variables"]]) {
  if (!is.null(container[[variable]])) next
  plot <- createJaspPlot(title = variable)
  plot$dependOn(optionContainsValue = list(variables = variable))
  container[[variable]] <- plot
  # ... fill the plot ...
}
```

Set `$position` for all children on every run, because new ones can come between old ones.

For options inside a `ComponentsList` or `TabView`, give the path: `$dependOn(nestedOptions = c("models", "1", "syntax"))`, or a list of paths.

## 2) `createJaspState()`

A state keeps any R object between runs, and is not displayed. Use it for everything slow, and for results that several tables and plots share:

```r
.computeModel <- function(jaspResults, dataset, options) {
  if (!is.null(jaspResults[["modelFit"]]))
    return()

  fitState <- createJaspState()
  fitState$dependOn(.modelDeps)          # only what changes the model, not how it is displayed
  jaspResults[["modelFit"]] <- fitState

  fitState$object <- try(myPackage::fitModel(.buildFormula(options), dataset))
}

.extractFit <- function(jaspResults) jaspResults[["modelFit"]]$object   # only reads, never writes
```

- Store errors too, as `try()` returns them. Otherwise every run computes them again.
- Store what is needed later, not whole environments: the state is saved in the `.jasp` file.

### Several fits

Store one fit per group or variable in a named list, and note the group on the object, so that it is known even for an error:

```r
fits <- lapply(split(dataset, dataset[[options[["group"]]]]), function(data) try(fitModel(data, options)))
for (group in names(fits))
  attr(fits[[group]], "group") <- group
fitState$object <- fits
```

### Update data without fitting again

If only a plotting option changes, the slow fit should stay. Use a second state with the plotting options as dependencies, as a marker:

```r
.updatePlotData <- function(jaspResults, dataset, options) {
  if (is.null(jaspResults[["modelFit"]]) || !is.null(jaspResults[["plotData"]]))
    return()

  plotState <- createJaspState()
  plotState$dependOn(c(.modelDeps, .plotDeps))
  jaspResults[["plotData"]] <- plotState
  plotState$object <- .makePlotData(jaspResults[["modelFit"]]$object, dataset, options)
}
```
