# JASP Module

## Run R

Use the Rscript path under *This Computer*. From the module root, run the following once per checkout and again if packages are missing. Proceed when it reports `READY`. If it reports `NOT READY`, follow the printed instructions.

```bash
Rscript --no-init-file .agents/setup.R
```

Keep the module's locked versions during testing. Ignore package update prompts. Keep test packages out of the module's renv library, `renv.lock` and `DESCRIPTION`. Never run `renv::snapshot()`.

Source the preamble in every new R process after setup. After R or QML edits, run `reinstallModule()` before testing. Wait for other R processes using this module to finish first. `devtools::load_all()` breaks QML loading.

```bash
Rscript --no-init-file -e 'source(".agents/r-preamble.R"); reinstallModule(); agentTestAnalysis("AnalysisName")'
```

For longer calls, use a scratch R script. Use the `func` from `inst/Description.qml` as the analysis name. With `hasWrappers: true`, edit `<func>Internal`.

```r
source(".agents/r-preamble.R")
options <- analysisOptions("AnalysisName")
options$dependent <- "contNormal"
set.seed(1)
results <- agentRunAnalysis("AnalysisName", "test.csv", options)
results <- agentRunAnalysis(jaspFile = "path/to/file.jasp", analysis = 1)
```

- Investigate with `agentRunAnalysis()`. Use `runAnalysis()` in automated tests. Keep output short. Never dump results with `str()` or JSON. Generate HTML only for a person, with `showToUser(results)`.
- Never create jaspResults objects yourself in R. This can crash the process.
- For form behaviour, option binding, state between runs or bugs specific to Desktop, use [test-in-jasp](.agents/skills/test-in-jasp/SKILL.md). Headless `.jasp` replay needs jaspBase 0.20.6 or later and loads only the first dataset.

## Tests

Use `x <- agentTestAnalysis("AnalysisName")` while working. Check `unique(x$tests$file)` for coverage. Run `x <- agentTestAll()` once on the final state and let it finish, even if quiet for several minutes.

Add or change tests only in `test-regression-<analysisname>.R`. The `library`, `verified`, `other` and unclassified `test-<analysisname>.R` files, their data and references are [protected](.agents/rules/testing-instructions.md#protected-tests).

The user reviews new and changed snapshots before a pull request. Accept them yourself only when explicitly asked. Follow the [snapshot review procedure](.agents/rules/testing-instructions.md#snapshot-review).

## Workflow

Work on a branch. Follow [fix-bug](.agents/skills/fix-bug/SKILL.md) for bugs and the [git workflow](.agents/guides/git-workflow.md) for branches, commits, briefings and pull requests. **Never push, open a pull request or merge without explicit user approval for that action.**

- Change CI workflows, local actions, runner selection, permissions or code ownership only when explicitly requested. Never weaken or skip checks to get a passing run. Report infrastructure failures separately.
- Apply the [pull request label](.agents/guides/git-workflow.md#pull-request-labels) that matches the change in each module.
- For every bug fix, increment the fourth component of `Version:` in `DESCRIPTION` by one and add a `Fixed` entry under `# <moduleName> (development version)` in `NEWS.md`. Create the section if missing. Follow [versioning and NEWS](.agents/guides/git-workflow.md#versioning-and-news) for all user-visible changes. Only create a beta or module release on explicit human request.
- Preserve the meaning of released analyses in saved files. Check [upgrades](.agents/guides/registration-and-upgrades.md#upgrades) when changing options, values, defaults or analysis names.
- For a new analysis, add the R function, QML form, registration, exports, regression tests and NEWS entry.

## Rules and guides

Read the rules for the files you change before editing. Claude Code loads them automatically.

| Files | Rules |
|-------|-------|
| `R/*.R`, `inst/qml/*.qml`, `inst/*.qml` | [Module architecture](.agents/rules/jasp-module-architecture.md) |
| `R/*.R` | [R code](.agents/rules/r-instructions.md) |
| `inst/qml/*.qml` | [QML forms](.agents/rules/qml-instructions.md) |
| `tests/testthat/`, `inst/examples/` | [Tests](.agents/rules/testing-instructions.md) |

Read the relevant guides when a change involves these subjects.

| Subject | Guide |
|---------|-------|
| Tables | [jasp-tables.md](.agents/guides/jasp-tables.md) |
| Plots | [jasp-plots.md](.agents/guides/jasp-plots.md) |
| Containers, HTML output, error messages | [jasp-containers-and-errors.md](.agents/guides/jasp-containers-and-errors.md) |
| `$dependOn()`, caching with `createJaspState()` | [jasp-dependencies-and-state.md](.agents/guides/jasp-dependencies-and-state.md) |
| Text that users see, in R or QML | [translation.md](.agents/guides/translation.md) |
| Reading results in R | [jasp-output-structure.md](.agents/guides/jasp-output-structure.md) |
| Registration, wrappers, exports, upgrades | [registration-and-upgrades.md](.agents/guides/registration-and-upgrades.md) |

- Ask before adding a dependency. Update `DESCRIPTION` and use `renv::record("<package>@<version>")` for it and any missing dependencies.
- Never hand-edit generated files (`R/*Wrapper.R`, `man/`, roxygen2-generated `NAMESPACE`, `po/`, `inst/po/`, `inst/qml/translations/`).
