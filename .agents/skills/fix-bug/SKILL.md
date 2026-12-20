---
name: fix-bug
description: >
  Fix a bug in a JASP module, from the report to the pull request: look for
  existing fixes and linked issues, reproduce, debug, fix, test, examine the
  consequences, brief the user. Use when the user reports a bug or an error,
  gives an issue or a .jasp file that shows one, or asks to debug an analysis.
---

# Fix a Bug

Follow these steps in order.

## 1) Is somebody already fixing it?

```bash
gh pr list --repo jasp-stats/<module> --state open --json number,title,headRefName,files \
  --jq '.[] | "\(.number) \(.title) [\(.headRefName)] \([.files[].path] | join(", "))"'
```

Look at titles, branches and changed files. Open every pull request that touches the code in question. If one fixes the bug, stop and tell the user. If one changes the same code, say so, and agree on how to go on.

Check the [upstream default branch](../../../.agents/guides/git-workflow.md#before-you-start) for a fix before reproducing the bug. If it has moved, work from its current tip while preserving local changes.

## 2) Which issues belong to it?

Start with the analysis and a distinctive symptom or short error fragment. Search open and closed issues in both trackers, including unlabelled reports. For example:

```bash
for repo in jasp-issues INTERNAL-jasp; do
  gh issue list --repo jasp-stats/$repo --state all --search '"meta-analysis" "moderators" "intercept"' --limit 5 --json number,title
done
```

If no good match appears, remove the narrowest term or try the wording users see. If the first five include several plausible matches, expand the search. Stop once you can distinguish duplicates from related issues.

- Read the candidates with their comments. Sort them into: the same bug, the same cause with another symptom, only related.
- Include duplicates and symptoms resolved by the same fix. Ask before adding work that materially expands the scope. Mention related issues separately.
- A closed issue with the same symptom may mean that the bug came back. Look at how it was fixed.
- `INTERNAL-jasp` is private, and not everyone has access. If you have none, say so. Never quote it in public places: commits, pull requests and tests get at most its number.

## 3) Reproduce and fix

**Reproduce it first.** Choose the first source that you have:

1. The reported `.jasp` file. Use `agentRunAnalysis(jaspFile = "<path>", analysis = 1)` and follow the [privacy rules](../../rules/testing-instructions.md#from-a-bug-report). If setup reports replay unavailable, use steps 2 or 3 for the calculation and verify saved-file behaviour in JASP.
2. A test of the analysis: `grep -rl "AnalysisName" tests/testthat/`. Copy its options and change them to those of the report.
3. The defaults: `options <- analysisOptions("AnalysisName")`. `str(options)` shows them, and the readiness check of the analysis (often `ready` or `.isReady()`) which of them must be set.

Check that you see what was reported: the status, the error in an element, the wrong value, the missing output. If you cannot reproduce it with jaspTools, or it concerns the form or what happens between runs, use [JASP itself](../test-in-jasp/SKILL.md). If that does not help either, ask for what is missing. Do not fix what you have not seen.

**Find the cause.** Follow the stack trace through the code and compare the options with the form. If necessary, [inspect intermediate values](#looking-at-values).

Write a [regression test](../../rules/testing-instructions.md#regression-tests) that fails before the fix. Make the smallest change that fully addresses the cause. Include the [patch bump and NEWS entry](../../../.agents/guides/git-workflow.md#versioning-and-news) with the fix. Keep that bump through follow-up edits and retests.

## 4) Did anything else change?

Reinstall and rerun the regression test and affected tests. For unexplained failures, compare only those tests with the unchanged baseline in a separate worktree. Record pre-existing failures. Investigate [protected tests](../../rules/testing-instructions.md#protected-tests) before proposing changes.

## 5) What else does the change affect?

Check each relevant point. Back claims that something is unaffected with a search or test. Distinguish confirmed results, checks that found no effect, and unverified cases. Report remaining uncertainty.

- **Everyone who uses the code you changed:** for each function that you changed, `grep -rn "<function>" R/`, and the same for the functions that call it, until you reach the analyses. Shared functions are often in the file of one analysis. Group callers that take the same path. Reuse tests that exercise the changed branch. For uncovered paths, run one representative analysis per distinct behaviour with options that actually reach it. Use small data and avoid repeating expensive fits.
- **The same mistake elsewhere:** the Bayesian or classical twin of the analysis, its other designs, code that was copied.
- **Other modules:** `gh search code --owner jasp-stats "<module>::"` helps find callers, including uses of `:::`.
- **Output that uses the same result:** other tables, plots, footnotes and exported columns. If a table changed, does the plot still agree with it?
- **What is kept between runs:** if the code now reads another option, `$dependOn()` must name it. See [jasp-dependencies-and-state.md](../../../.agents/guides/jasp-dependencies-and-state.md).
- **Saved files and R syntax:** check compatibility with earlier options, values and defaults. Follow the [upgrade guide](../../../.agents/guides/registration-and-upgrades.md#upgrades).
- **Edge cases near the bug:** missing values, one observation, one group, several variables, a split, column types, an option switched off.
- **Results that were published with the bug:** if numbers change, users must find it in `NEWS.md`, with what was wrong and since when.

## 6) Solve what you found

Fix the negative consequences and go back to step 4, until step 5 finds nothing new. If a consequence cannot be avoided, or the fix grows beyond the bug, stop and let the user decide.

## 7) Commit, brief, ask

Follow the [git workflow](../../../.agents/guides/git-workflow.md). Include the cause, regression test, resolved and related issues, consequences for users and any uncertainty or relevant checks you could not complete. Explain why each changed table or figure differs. Complete [snapshot review](../../rules/testing-instructions.md#snapshot-review) before asking about a pull request.

## Looking at values

`browser()` and `recover()` do not work in `Rscript`. Save the values just before the line that fails:

```r
# DEBUG: REMOVE
debugFile <- tempfile("jasp-debug-", dirname(tempdir()), ".rds")
saveRDS(list(rows = rows, fit = fit, options = options), debugFile)
message("DEBUG: ", debugFile)
```

Use `dirname(tempdir())` so the file survives the process. Save only the values needed for the failing case. **Never serialize jaspResults or anything containing it. This crashes R.**

Reinstall, reproduce, then use `readRDS()` with the printed path in the next call. Delete the file and remove the debug code afterwards. Check with `grep -rn "DEBUG: REMOVE" R/`.
