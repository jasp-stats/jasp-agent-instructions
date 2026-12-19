---
name: fix-debug-analysis
description: >
  Guide for debugging JASP analysis functions via code inspection and saveRDS
  state capture. Use when fixing bugs, troubleshooting errors, or debugging R
  analysis functions in JASP modules via direct Rscript calls. Also use when a user
  provides a .jasp file to reproduce an issue.
---

# Fix & Debug JASP Analysis

Quick reference for debugging JASP analysis functions with direct Rscript calls.

**Note**: `browser()` and `recover()` require an interactive R console and **do not work** in non-interactive Rscript calls.

---

## 1) Debugging Approaches

There are two approaches, in order of preference:

### Approach A: Code Inspection (try first)

Many bugs — especially logic errors, missing branches, wrong conditions — are solvable by reading the code and tracing the control flow. This is faster and doesn't require instrumenting code.

1. **Reproduce**: Bootstrap a `runAnalysis()` call (Step 0) and confirm the issue
2. **Read**: Trace the code path from the entry-point function through the relevant helpers
3. **Identify**: Look for logic errors — wrong conditions, missing option checks, incorrect branching
4. **Fix**: Edit the source, reinstall, and verify

**Use this when**: Output is missing, wrong options are checked, a feature works in one analysis type but not another, UI options don't match R-side logic.

### Approach B: saveRDS State Capture (escalation)

When the bug depends on runtime values that can't be deduced from code reading alone.

1. **Instrument**: Add saveRDS() before the error location
2. **Capture**: Reinstall and run the analysis, copy debug path from console
3. **Inspect**: Load saved state and examine values via Rscript
4. **Fix**: Develop and test fix using captured state
5. **Verify**: Remove debug code, reinstall, confirm fix works

**Use this when**: Error depends on specific data values, unexpected NULL/type, dimension mismatches, or the code path is too complex to trace by reading.

---

## 2) Reproducing the Issue

### Step 0: Bootstrap a Reproducible Analysis Run

Before debugging, you need a working `runAnalysis()` call that reproduces the error. Choose the first applicable source:

#### Option A: User provides a .jasp file

```r
set.seed(1)
results <- jaspTools::runAnalysisFromJaspFile("path/to/file.jasp", analysis = 1, view = FALSE)
```

`analysis` is the position or name of the analysis in the file. Pick the one that matches the error. With jaspBase before 0.20.6, use the second variant under "Running a Specific Analysis" in the main instructions, and mind its limit for files from older module versions.

#### Option B: Extract from existing unit tests (most common fallback)

When no .jasp file is provided, **search test files first**. Test files contain pre-configured options and dataset references that are known to produce complete output.

1. **Find the test file** for the analysis in `tests/testthat/`:
   ```
   grep -r "AnalysisName" tests/testthat/
   ```

2. **Determine the input pattern** used in the test. Tests use one of two patterns:

   **Pattern 1 — .jasp file** (look for `examplePath`, `runAnalysisFromJaspFile`, `runAnalysisSyntax` or `analysisOptions(jaspFile)`; all `test-library-*`, `test-verified-*` and `test-other-*` files): run that file as in Option A.

   **Pattern 2 — inline options** (look for `analysisOptions("AnalysisName")` with explicit option assignments):
   ```r
   # Copy the options setup from the test verbatim
   options <- jaspTools::analysisOptions("AnalysisName")
   options$dependent  <- "contNormal"    # copy from test
   options$group      <- "contBinom"     # copy from test
   # ... copy ALL option assignments from the test ...
   set.seed(1)
   results <- jaspTools::runAnalysis("AnalysisName", "test.csv", options, view = FALSE)   # the dataset of the test
   ```

3. **Modify options** to match the bug-triggering scenario (e.g., enable/disable specific checkboxes).

4. **Verify reproduction**: Check that the issue is reproduced — this could be a `"fatalError"` or `"validationError"` status, an error message in a specific output element, incorrect values, missing output, etc., depending on what the user reported.

#### Option C: Build options from scratch (last resort)

Only when no tests or examples exist:

```r
options <- jaspTools::analysisOptions("AnalysisName")
# Set required inputs — check the readiness condition of the analysis (often `ready` or `.isReady()`)
# to discover which options must be non-empty
options$dependent <- "contNormal"
options$group     <- "contBinom"
set.seed(1)
results <- jaspTools::runAnalysis("AnalysisName", "test.csv", options, view = FALSE)
```

**Tip**: `jaspTools::analysisOptions("AnalysisName")` returns all options with their QML defaults. Inspect it with `str(options)` to understand available options and their types.

---

## 3) saveRDS Workflow (Approach B)

Use these steps when code inspection alone is insufficient and you need to examine runtime values.

### Step 1: Identify Error Location

From the error message and stack trace, locate the function and approximate line where the error occurs.

**Example**: Stack trace shows `.buildTable()` → `table$addFootnote()` → error

### Step 2: Instrument Code

Add saveRDS() just **before** the line that's failing:

```r
.buildTable <- function(jaspResults, options) {
    # ... existing code ...

    someVariable <- computeSomething(data, options)

    # DEBUG: REMOVE - save state before error
    debug_file <- tempfile("jasp_debug_", dirname(tempdir()), ".rds")
    saveRDS(list(
        someVariable = someVariable,
        relatedData = relatedData,
        fit = fit,
        options = options
        # Include ALL relevant variables
    ), debug_file)
    message("DEBUG: Saved to ", debug_file)

    # The line that's failing
    processData(someVariable)
}
```

**Critical rules**:
- Always use marker comment `# DEBUG: REMOVE`
- **Never save `jaspResults`** (crashes R)
- Save to a new file in `dirname(tempdir())`, as above. R deletes `tempdir()` itself when the Rscript call ends, so the next call could not read the file
- Include `message()` to print path to console
- Save ALL variables that might be relevant

### Step 3: Reinstall and Capture

```r
# Via Rscript
reinstallModule()

# Re-run the analysis with the code from Step 0

# Console output will show:
# DEBUG: Saved to C:/Users/.../Temp/jasp_debug_1a2b3c.rds
```

Copy the debug path from the console output.

### Step 4: Inspect Captured State

```r
# Via Rscript
debug_path <- "C:/Users/.../Temp/jasp_debug_1a2b3c.rds"
debug_data <- readRDS(debug_path)

# Examine structure
str(debug_data)

# Inspect specific variables
print(debug_data$someVariable)
sapply(debug_data$someVariable, class)
any(sapply(debug_data$someVariable, is.null))

# Check attributes
for (i in seq_along(debug_data$relatedData)) {
    cat("Item", i, "attribute:", attr(debug_data$relatedData[[i]], "someAttr"), "\n")
}
```

**Goal**: Identify the exact values causing the error.

### Step 5: Develop Fix

Based on inspection, develop fix logic using the saved objects:

```r
# Via Rscript
# Test the fix logic interactively using saved state

# Example: Filter out invalid values
someVariable_clean <- Filter(function(x) !is.null(x) && is.finite(x), debug_data$someVariable)
print(someVariable_clean)  # Verify it works

# Try the fix
for (i in seq_along(someVariable_clean)) {
    cat("Would process item:", someVariable_clean[[i]], "\n")
}
```

Once fix logic works, implement it in the source file.

### Step 6: Clean Up and Verify

1. Apply fix to source file
2. **Remove all debug code** (saveRDS(), message(), and "# DEBUG: REMOVE" markers)
3. Delete the captured file: `unlink(debug_path)`
4. Reinstall and verify:

```r
# Via Rscript
reinstallModule()

# Re-run the analysis with the code from Step 0, then check overall status
cat("Status:", results$status, "\n")
```

5. **Verify the specific issue is resolved** — don't just check `results$status`:
   - If the bug was missing output: confirm the output element now exists in `results$results`
   - If the bug was wrong values: check the specific table/cell values
   - If the bug was an error in a subcomponent: navigate to that component and verify no error
   - If the bug was a crash: confirm status is `"complete"`

6. Search for any remaining debug code before committing:

```bash
grep -r "DEBUG: REMOVE" R/
grep -r "saveRDS(" R/
```

---

## 4) What to Save

| Location | Objects to save | DON'T save |
|----------|----------------|------------|
| **Model fitting** | `dataset`, `options`, function args, intermediate values | `jaspResults`, `...` (ellipsis args) |
| **Row building** | `fit`, `attr(fit, "group")`, computed rows, `options` | Parent containers, environments |
| **Table assembly** | `rows` list, intermediate data.frames | Full fit objects if not needed |
| **Error handling** | Error object, variables being processed when error occurred | Large intermediate objects |

**Golden rule**: When unsure, save it. Missing a variable means re-running the entire capture process.

---

## 5) Real-World Example

**Error**: `jaspTable$addFootnote expects 'message' to be a string!`

**Workflow**:

1. **Loaded .jasp file and reproduced error**:
   ```r
   set.seed(1)
   results <- jaspTools::runAnalysisFromJaspFile("path/to/file.jasp", analysis = 1, view = FALSE)
   # → Status: fatalError
   ```

2. **Identified error location**: Stack trace → `.buildTable()` at specific line

3. **Instrumented code**:
   ```r
   footnotes <- unique(lapply(dataList, attr, which = "footnote"))

   # DEBUG: REMOVE
   debug_file <- tempfile("jasp_debug_", dirname(tempdir()), ".rds")
   saveRDS(list(
       footnotes = footnotes,
       dataList = dataList
   ), debug_file)
   message("DEBUG: Saved to ", debug_file)

   for (i in seq_along(footnotes))
       table$addFootnote(footnotes[[i]])
   ```

4. **Captured state**:
   ```r
   reinstallModule()
   # run step 1 again
   # Console: DEBUG: Saved to C:/Users/.../Temp/jasp_debug_1a2b3c.rds
   ```

5. **Inspected**:
   ```r
   debug_data <- readRDS("C:/Users/.../Temp/jasp_debug_1a2b3c.rds")
   str(debug_data$footnotes)
   # List of 2
   #  $ : chr "Some footnote text..."
   #  $ : NULL  ← THE PROBLEM
   ```

6. **Root cause**: `unique()` preserves NULL values → loop called `addFootnote(NULL)` → error

7. **Implemented fix**:
   ```r
   footnotes <- unique(lapply(dataList, attr, which = "footnote"))
   footnotes <- Filter(Negate(is.null), footnotes)  # Filter NULLs
   for (i in seq_along(footnotes))
       table$addFootnote(footnotes[[i]])
   ```

8. **Verified**:
   ```r
   reinstallModule()
   # run step 1 again
   # → Status: complete ✓
   ```

**Time**: ~5 minutes from error to verified fix.

---

## 6) Advanced Techniques

### Conditional Saving

For errors in specific iterations/groups:

```r
# Only save when condition is met
for (i in seq_along(items)) {
    if (i == 47) {  # Error only in iteration 47
        saveRDS(list(item = items[[i]], i = i), file.path(dirname(tempdir()), "jasp_debug_iter47.rds"))
        message("DEBUG: Saved iteration 47")
    }
    result <- process(items[[i]])
}
```

### Multiple Checkpoints

Narrow down error location by saving at multiple points:

```r
# Checkpoint 1
saveRDS(list(step = "before_transform", data = data),
        file.path(dirname(tempdir()), "jasp_debug_checkpoint1.rds"))

data_transformed <- transform(data)

# Checkpoint 2
saveRDS(list(step = "after_transform", data_transformed = data_transformed),
        file.path(dirname(tempdir()), "jasp_debug_checkpoint2.rds"))
```

---

## 7) Common Error Patterns

### Pattern 1: Unexpected NULL

**Symptom**: "argument is NULL" or "expects X to be a Y"

**Debugging**:
```r
saveRDS(list(suspect_var = suspect_var, related_vars = list(...)), ...)
# Inspect: is.null(debug_data$suspect_var)
```

### Pattern 2: Wrong Type/Class

**Symptom**: "cannot coerce X to Y" or "is not a valid type"

**Debugging**:
```r
saveRDS(list(var = var, class = class(var), str = capture.output(str(var))), ...)
# Inspect: class(debug_data$var), attributes(debug_data$var)
```

### Pattern 3: Dimension Mismatch

**Symptom**: "dims [product X] do not match length of object [Y]"

**Debugging**:
```r
saveRDS(list(obj = obj, dims = dim(obj), length = length(obj)), ...)
# Inspect: dim(debug_data$obj), length(debug_data$obj)
```

### Pattern 4: Index Out of Bounds

**Symptom**: "subscript out of bounds" or "undefined columns selected"

**Debugging**:
```r
saveRDS(list(container = container, index = i, length = length(container)), ...)
# Inspect: i vs length(debug_data$container), names(debug_data$container)
```

---

## 8) Safety Checklist

Before committing code:

- [ ] All `# DEBUG: REMOVE` markers removed
- [ ] All `saveRDS()` calls removed
- [ ] All debug `message()` calls removed
- [ ] Verified with: `grep -r "DEBUG: REMOVE" R/`
- [ ] Captured `jasp_debug_*.rds` files deleted
- [ ] Reinstalled and tested: analysis completes successfully
