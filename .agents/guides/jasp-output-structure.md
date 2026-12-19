# Structure of the Results

What `agentRunAnalysis()` and `runAnalysis()` return. `agentRunAnalysis()` prints the path of every element, so start there.

```r
results$status                # "complete", "validationError" (failed input check) or "fatalError" (crash)
results$results               # the output: containers, tables, plots, HTML, by the keys of jaspResults
results$results$errorMessage  # only if the status is not "complete"
results$state$figures         # the plot objects
results$state$other           # what createJaspState() stored
```

## Elements in `results$results`

| Element | Recognize it by | Contents |
|---------|-----------------|----------|
| Container | `collection` | Named list of its elements |
| Table | `schema` | `data`, `schema$fields`, `footnotes`, `title`, `status` |
| Plot | `width`, `height` | `data`: the name of the plot in `results$state$figures` |
| HTML | `rawtext` | The text |
| Any of them, failed | `error$errorMessage` | The message that the user sees |

The key of an element in a container is the key of the container, `_`, and its own key. Containers can be nested:

```r
results[["results"]][["summary"]][["collection"]][["summary_tests"]][["data"]]
```

**Tables:** `data` is a list of rows. Each row is a named list with the fields in alphabetical order, not in the order of the columns. `schema$fields` has the columns in their order, with `name`, `title`, `type`, `format` and `overTitle`. A footnote has `text`, `symbol`, `cols` and `rows`. `.isNewGroup` in a row marks a line between groups.

**Plots:**

```r
plotName <- results[["results"]][["myPlot"]][["data"]]
plot     <- results[["state"]][["figures"]][[plotName]][["obj"]]
```

`plot` is a ggplot, a `jaspGraphsPlot` with the panels in `$subplots`, or a `jaspPlotRecipe`, which `jaspGraphs::materializeJaspPlotRecipe(plot)` turns into a plot.
