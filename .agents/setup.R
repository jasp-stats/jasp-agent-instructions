# Prepares R for this module. Run it once per checkout, and again whenever R reports that something is missing:
#
#   Rscript --no-init-file .agents/setup.R            installs what is missing
#   Rscript --no-init-file .agents/setup.R --update   also gets the newest jaspTools and jaspSyntax
#
# - The packages of the module, in the versions of renv.lock, go into the renv library of this checkout.
# - The packages for testing (jaspTools, jaspSyntax, testthat, vdiffr, ...) go into one library that all modules share.
#   They do not belong in renv.lock or DESCRIPTION.
#
# The last line says READY, or NOT READY with what to do.

problem <- function(...) {
  message("\nNOT READY: ", ...)
  quit(status = 1)
}

if (!file.exists("inst/Description.qml") || !file.exists("renv.lock"))
  problem("run this in the main folder of a JASP module.")
if (!requireNamespace("renv", quietly = TRUE))
  problem("the package renv is missing. Ask the user to run install.packages(\"renv\") in ", R.home(), ".")
if (packageVersion("renv") == "1.2.3")
  problem("renv 1.2.3 cannot restore the renv.lock of a JASP module. Ask the user to run install.packages(\"renv\").")

minor   <- function(version) sub("^([0-9]+[.][0-9]+).*", "\\1", version)
lockedR <- renv::lockfile_read("renv.lock")$R$Version
if (minor(lockedR) != minor(getRversion()))
  problem("renv.lock is for R ", lockedR, ", but this is R ", getRversion(), " (", R.home(), "). Use R ", minor(lockedR),
          ", and correct the path under \"This Computer\" in .agents/AGENTS.md.")

# renv.lock files made on a computer in another language need this
invisible(Sys.setlocale("LC_ALL", if (.Platform$OS.type == "windows") "English_United States.utf8" else "C.UTF-8"))

# Without a token GitHub allows 60 requests per hour, and one setup can use most of them
githubLimit <- function() {
  text  <- tryCatch(readLines("https://api.github.com/rate_limit", warn = FALSE), error = function(e) "")
  text  <- gsub("\\s", "", paste(text, collapse = ""))
  field <- function(name) as.numeric(sub(paste0(".*\"core\":[{][^}]*\"", name, "\":([0-9]+).*"), "\\1", text))
  if (!nzchar(Sys.getenv("GITHUB_PAT")) && grepl("\"core\"", text) && field("remaining") < 5)
    paste0("GitHub allows no more downloads without a token until ", format(as.POSIXct(field("reset")), "%H:%M"),
           ". Run this again then, or ask the user to set GITHUB_PAT.")
}
install <- function(what, code) {
  tryCatch(code, error = function(e) {
    limit <- githubLimit()
    problem("could not install ", what, ". ", if (is.null(limit)) conditionMessage(e) else limit)
  })
}

# Without renv::load(), everything below goes into the personal library of the user
options(renv.config.synchronized.check = FALSE)
renv::load(quiet = TRUE)
activate  <- "renv/activate.R" # restore() replaces it with the one of the installed renv
committed <- if (file.exists(activate)) readBin(activate, "raw", file.size(activate))
install("the packages of renv.lock", renv::restore(prompt = FALSE))
if (!is.null(committed)) writeBin(committed, activate)

# The same path as in r-preamble.R
toolsLibrary <- file.path(tools::R_user_dir("jasp-agents", "cache"), paste0("R-", getRversion()[, 1:2], "-", R.version$platform))
dir.create(toolsLibrary, recursive = TRUE, showWarnings = FALSE)
requiredTools <- c("agentRunAnalysis", "acceptSnapshots")
missingTools <- function() {
  if (!file.exists(file.path(toolsLibrary, "jaspTools", "NAMESPACE")))
    return(requiredTools)
  setdiff(requiredTools, parseNamespaceFile("jaspTools", toolsLibrary)$exports)
}
if ("--update" %in% commandArgs(TRUE) || length(missingTools()) > 0L)
  install("the packages for testing",
          renv::install(c("jasp-stats/jaspTools", "jasp-stats/jaspSyntax@development"), library = toolsLibrary, prompt = FALSE))
missing <- missingTools()
if (length(missing))
  problem("jaspTools in ", toolsLibrary, " lacks ", paste(missing, collapse = ", "), ".")

.libPaths(c(.libPaths(), toolsLibrary))
options(jaspTools.checkUpdates = FALSE)
library(jaspTools, lib.loc = toolsLibrary)
desktop <- "/opt/jasp-desktop" # in the JASP container
if (!file.exists(file.path(toolsLibrary, "jaspTools", "setup_complete.txt")))
  install("the files that jaspTools needs", # jaspBase and jaspGraphs stay those of renv.lock
          setupJaspTools(pathJaspDesktop = if (dir.exists(desktop)) desktop, installJaspModules = FALSE, installJaspCorePkgs = FALSE))

source(".agents/r-preamble.R")
install("the module", reinstallModule())

if (packageVersion("jaspBase") < "0.20.6")
  message("Direct .jasp replay unavailable with jaspBase ", packageVersion("jaspBase"),
          " (requires 0.20.6). Keep the lockfile. Use data and options for calculation tests.")

version <- function(package) paste(package, packageVersion(package))
message("\nREADY: R ", getRversion(), ", ", version("jaspBase"), ", ", version("jaspTools"), ", ", version("jaspSyntax"))
