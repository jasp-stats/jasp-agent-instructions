---
name: fix-bug
description: >
  Fix a bug in a JASP module, from the report to the pull request: look for
  existing fixes and linked issues, reproduce, debug, fix, test, examine the
  consequences, brief the user. Use when the user reports a bug or an error,
  gives an issue or a .jasp file that shows one, or asks to debug an analysis.
---

# Fix a Bug

Go through the steps in order. Tell the user in between only what they need to decide.

## 1) Is somebody already fixing it?

```bash
gh pr list --repo jasp-stats/<module> --state open --json number,title,headRefName,files \
  --jq '.[] | "\(.number) \(.title) [\(.headRefName)] \([.files[].path] | join(", "))"'
git fetch && git log --oneline HEAD..origin/master
```

Look at titles, branches and changed files. Open every pull request that touches the code in question. If one fixes the bug, stop and tell the user. If one changes the same code, say so, and agree on how to go on.

Update the branch first if `master` has moved, because the bug may be fixed there.

## 2) Which issues belong to it?

Search both trackers, open and closed, with several words: the analysis, the symptom, the error message.

```bash
for repo in jasp-issues INTERNAL-jasp; do
  gh issue list --repo jasp-stats/$repo --state all --label "Module: <module>" --search "<words>" --limit 20
  gh issue list --repo jasp-stats/$repo --state all --search "<words>" --limit 20   # many have no label
done
```

- Read the candidates with their comments. Sort them into: the same bug, the same cause with another symptom, only related.
- Solve the first two kinds together. Mention the third kind, and leave it alone.
- A closed issue with the same symptom may mean that the bug came back. Look at how it was fixed.
- `INTERNAL-jasp` is private, and not everyone has access. If you have none, say so. Never quote it in public places: commits, pull requests and tests get at most its number.

## 3) Reproduce and fix

**Reproduce it first.** Choose the first source that you have:

1. The `.jasp` file of the report: `agentRunAnalysis(jaspFile = "<path>", analysis = 1)`. It can hold private data: never commit it, see [testing-instructions.md](../../rules/testing-instructions.md#from-a-bug-report).
2. A test of the analysis: `grep -rl "AnalysisName" tests/testthat/`. Copy its options and change them to those of the report.
3. The defaults: `options <- analysisOptions("AnalysisName")`. `str(options)` shows them, and the readiness check of the analysis (often `ready` or `.isReady()`) which of them must be set.

Check that you see what was reported: the status, the error in an element, the wrong value, the missing output. If you cannot reproduce it with jaspTools, or it concerns the form or what happens between runs, use [JASP itself](../test-in-jasp/SKILL.md). If that does not help either, ask for what is missing. Do not fix what you have not seen.

**Find the cause**, not just the place of the error. Start from the stack trace in the message, and read the code from there. Missing branches, wrong conditions and options that do not match the form can be found by reading. For values that you cannot deduce, see [Looking at values](#looking-at-values).

**Write the regression test** that fails now, as [testing-instructions.md](../../rules/testing-instructions.md#3-writing-a-regression-test) describes. Then fix the cause with the smallest change that does it fully. No unrelated cleanup.

## 4) Did anything else change?

Run `reinstallModule()`, then `agentTestAnalysis("AnalysisName")`, and `agentTestAll()` at the end. If tests fail that your change should not touch, run them without it too (`git stash push R inst`, install, test, `git stash pop`, install): failures that were there already are not yours, but the user should know them.

A failing protected test means that the fix is wrong, until you can show that the test is. See [Protected tests](../../rules/testing-instructions.md#protected-tests).

## 5) What else does the change affect?

Tests do not cover everything. Go through the whole list. Never write "not affected" from memory: run the search or the analysis, and keep what it showed for the briefing.

- **Everyone who uses the code you changed:** for each function that you changed, `grep -rn "<function>" R/`, and the same for the functions that call it, until you reach the analyses. Shared functions are often in the file of one analysis. Run each analysis that you reach once with `agentRunAnalysis()`.
- **The same mistake elsewhere:** the Bayesian or classical twin of the analysis, its other designs, code that was copied.
- **Other modules:** `gh search code --owner jasp-stats "<module>::"` shows all functions that they use, also with `:::`.
- **Output that uses the same result:** other tables, plots, footnotes and exported columns. If a table changed, does the plot still agree with it?
- **What is kept between runs:** if the code now reads another option, `$dependOn()` must name it. See [jasp-dependencies-and-state.md](../../guides/jasp-dependencies-and-state.md).
- **Saved `.jasp` files and R syntax:** they break when an option, a value or a default changes. Then `inst/Upgrades.qml` is needed.
- **Edge cases near the bug:** missing values, one observation, one group, several variables, a split, column types, an option switched off.
- **Results that were published with the bug:** if numbers change, users must find it in `NEWS.md`, with what was wrong and since when.

## 6) Solve what you found

Fix the negative consequences and go back to step 4, until step 5 finds nothing new. If a consequence cannot be avoided, or the fix grows beyond the bug, stop and let the user decide.

## 7) Commit, brief, ask

Commit as described in the [git workflow](../../guides/git-workflow.md), and brief the user:

- **Cause** and **fix**, in a sentence or two each.
- **Issues** that this solves, and those that are only related.
- **Tests:** the regression test you added, and the result of the whole suite.
- **Consequences:** what changes for users, and one line for each point of step 5 with what you ran and what it showed. If you left a point out, say why.
- **Changed protected tests**, if any, each with its reason and evidence.
- **Changed tables and figures:** open the review page with `showToUser(x$snapshotReviews)`, and say why each one changed.

The user approves these changes first, as [New and Changed Snapshots](../../rules/testing-instructions.md#5-new-and-changed-snapshots) describes. Apply their decisions, run the tests again and commit the references. Then ask whether to open a pull request. Do not push before the answer.

---

## Looking at values

`browser()` and `recover()` do not work in `Rscript`. Save the values just before the line that fails:

```r
# DEBUG: REMOVE
debugFile <- tempfile("jasp-debug-", dirname(tempdir()), ".rds")
saveRDS(list(rows = rows, fit = fit, options = options), debugFile)
message("DEBUG: ", debugFile)
```

- Take `dirname(tempdir())`, because R deletes `tempdir()` at the end of the call. This folder is another one in each call, so take the path from the message.
- **Never save `jaspResults`** or objects that contain it. This crashes R.
- Save everything that may matter, so that you need to do it only once. In a loop, save only in the iteration that fails.

Run `reinstallModule()` and the analysis. In the next call, read the file that the message names with `readRDS()`, look at it with `str()`, and try the fix on the saved values.

Typical causes: a `NULL` that `unique()` or `lapply()` kept, a factor where a number is expected, one row or column that drops to a vector, a group without observations, an option that the form has disabled but still sends.

At the end, delete the file and the code: `grep -rn "DEBUG: REMOVE" R/` must find nothing.
