# JASP Module

This is a JASP module: QML forms in `inst/qml/` pass options to R analyses in `R/`. On github.com, Copilot reads only this file. The full instructions come from [jasp-agent-instructions](https://github.com/jasp-stats/jasp-agent-instructions) and are git-ignored here.

When reviewing or changing code, check that:

- **Options match.** A QML `name` is the exact R option key. Every `options[["name"]]` in R, and every `$dependOn()` entry, must exist in the QML form. Use `if (options[["flag"]])`, not `isTRUE()`, which hides missing options.
- **Renamed options are migrated.** For a released analysis, renaming an option needs an entry in `inst/Upgrades.qml`.
- **Output updates.** Every table, plot, container and state object needs a `$dependOn()` that covers all options affecting it, directly or through its container.
- **Validation is targeted.** Check the dataset and free text (`TextField`, `FormulaField`) in R. The form already checks other options.
- **Text is translatable.** Use `gettext()`, `gettextf()` or `ngettext()` in R and `qsTr()` in QML. Use `%1$s` placeholders when there are several, and `%%` for a percent sign in `gettextf()`.
- **R code follows the module style.** Use `package::function()`, never `library()` or `require()`, and camelCase names. Avoid new dependencies; a needed one goes into `DESCRIPTION` and `renv.lock`.
- **Tests cover the change.** Tests in `tests/testthat/` use `jaspTools`. Changed expected values or plot snapshots need an explanation.
