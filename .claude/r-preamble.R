# Shared bootstrap for direct Rscript invocations.
#
# Agents call R directly -- every Rscript call is a fresh process, so source
# this first to load the project library and configure jaspTools:
#
#   Rscript --no-init-file -e 'source(".claude/r-preamble.R"); agentTestAll()'
#
# Run .claude/session_startup.R once first to install the module and jaspTools.
# Do so too if jaspTools says here that it is not configured. Do not call
# setupJaspTools() in every process: it deletes its files and downloads them
# again, and by default it replaces the jaspBase and jaspGraphs of renv.lock.

renv::load()
library(jaspTools)
setPkgOption("module.dirs", ".")
setPkgOption("reinstall.modules", FALSE)
