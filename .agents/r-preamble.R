# Every Rscript call is a new process, so source this first:
#
#   Rscript --no-init-file -e 'source(".agents/r-preamble.R"); agentTestAnalysis("AnalysisName")'
#
# It finds the packages that .agents/setup.R installed, loads jaspTools, and gives you reinstallModule() and showToUser().

options(renv.config.synchronized.check = FALSE) # the module itself is not in renv.lock, so it always reports something
suppressMessages(renv::load(quiet = TRUE))
# The same path as in setup.R
toolsLibrary <- file.path(tools::R_user_dir("jasp-agents", "cache"), paste0("R-", getRversion()[, 1:2], "-", R.version$platform))
if (!all(dir.exists(file.path(c(.libPaths()[1], toolsLibrary), c("jaspBase", "jaspTools")))))
  stop("R is not set up for this module. Run: Rscript --no-init-file .agents/setup.R", call. = FALSE)

# The library of the module comes first, so the analysis runs with the packages of renv.lock. Only jaspTools and
# jaspSyntax always come from the library for testing.
.libPaths(c(.libPaths(), toolsLibrary))
# The Windows release bridge bundles Qt. A Qt kit on PATH can make its child
# load incompatible platform plugins and wait on a dialog. Respect explicit runtimes.
if (.Platform$OS.type == "windows") local({
  runtime <- Sys.getenv(c("JASPSYNTAX_QT_DIR", "JASPSYNTAX_RUNTIME_DIR", "JASPSYNTAX_LIB_DIR",
                          "JASPSYNTAX_LIB_PATH", "JASP_BUILD_DIR"))
  provenance <- file.path(toolsLibrary, "jaspSyntax", "libs", .Platform$r_arch, "SyntaxInterface.provenance")
  if (!any(nzchar(runtime)) && file.exists(provenance) &&
      any(startsWith(readLines(provenance, warn = FALSE), "binary_origin=https://github.com/jasp-stats/jaspSyntax/releases/"))) {
    paths <- strsplit(Sys.getenv("PATH"), .Platform$path.sep, fixed = TRUE)[[1L]]
    kit <- file.exists(file.path(paths, "Qt6Core.dll")) & dir.exists(file.path(dirname(paths), "plugins", "platforms"))
    if (any(kit))
      Sys.setenv(PATH = paste(paths[!kit], collapse = .Platform$path.sep))
  }
})
options(jaspTools.checkUpdates = FALSE)
invisible(loadNamespace("jaspSyntax", lib.loc = toolsLibrary))
library(jaspTools, lib.loc = toolsLibrary)
suppressMessages({
  setPkgOption("module.dirs", ".")
  setPkgOption("reinstall.modules", FALSE)
})

# Install the module again after a change. Unlike renv::install("."), this works offline and does not touch other
# packages. Unlike install.packages(), it shows why an installation failed.
reinstallModule <- function() {
  libraries <- Sys.getenv("R_LIBS", NA)
  Sys.setenv(R_LIBS = paste(.libPaths(), collapse = .Platform$path.sep))
  on.exit(if (is.na(libraries)) Sys.unsetenv("R_LIBS") else Sys.setenv(R_LIBS = libraries))
  output <- suppressWarnings(system2(
    file.path(R.home("bin"), "R"),
    c("CMD", "INSTALL", "--no-multiarch", paste0("--library=", shQuote(.libPaths()[1])), "."),
    stdout = TRUE, stderr = TRUE
  ))
  if (!is.null(attr(output, "status")))
    stop("the module was not installed:\n", paste(utils::tail(output, 20), collapse = "\n"), call. = FALSE)
}

# Nothing opens by itself in the browser of the user. To show them something on purpose, call showToUser() with the
# results of an analysis or with the path of an HTML file, such as x$snapshotReviews. It returns the path of the page.
browserOfUser <- getOption("browser")
options(browser = function(url) message("Not opened in the browser: ", url))
showToUser <- function(x) {
  page <- unlist(x)
  if ("results" %in% names(x)) {
    blocked <- options(browser = function(url) page <<- url)
    on.exit(options(blocked))
    view(x)
    # R deletes its temporary folder at the end of the call, so keep a copy
    folder <- tempfile("jasp-results-", dirname(tempdir()))
    dir.create(folder)
    file.copy(list.files(dirname(page), full.names = TRUE), folder, recursive = TRUE)
    page <- normalizePath(file.path(folder, basename(page)), winslash = "/")
  }
  for (file in page) utils::browseURL(file, browser = browserOfUser)
  message("Opened for the user: ", paste(page, collapse = ", "))
  invisible(page)
}
