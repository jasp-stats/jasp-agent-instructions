# JASP Module - one-time R setup
# Installs the module and jaspTools into the project library.
#
# Run once per checkout, in an interactive R session or directly:
#   Rscript --no-init-file -e 'source(".claude/session_startup.R")'
#
# Afterwards agents call R directly, sourcing .claude/r-preamble.R for the
# per-call bootstrap.

# Fix locale issue with renv.lock files created on non-English systems
if (.Platform$OS.type == "windows") {
  Sys.setlocale("LC_ALL", "English_United States.utf8")
} else {
  Sys.setlocale("LC_ALL", "C.UTF-8")
}

if (packageVersion("renv") == "1.2.3") {
  stop("renv 1.2.3 cannot restore the renv.lock of a JASP module. Ask the user to run install.packages(\"renv\").")
}

# Without renv::load(), everything below goes into the personal library.
# renv::restore() first so lockfile-pinned versions win for shared deps,
# then the module + jaspTools.
renv::load()
activate <- "renv/activate.R" # restore() replaces it with the one of the installed renv
committed <- if (file.exists(activate)) readBin(activate, "raw", file.size(activate))
renv::restore(prompt = FALSE)
if (!is.null(committed)) writeBin(committed, activate)
renv::install(c(".", "jasp-stats/jaspTools"), prompt = FALSE)
library(jaspTools)
# Keep the jaspBase and jaspGraphs of renv.lock: by default this installs the newest ones.
setupJaspTools(pathJaspDesktop = NULL, installJaspModules = FALSE, installJaspCorePkgs = FALSE)
setPkgOption("module.dirs", ".")
setPkgOption("reinstall.modules", FALSE)
