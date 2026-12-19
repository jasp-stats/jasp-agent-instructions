---
paths:
  - "**"
---

# Git Workflow Instructions

## Commit Message Style

**Be extremely concise. Sacrifice grammar for concision.**

### Format:
```
<type>: <short description>

[optional body if needed]
```

### Types:
- `feat:` - New feature or analysis
- `fix:` - Bug fix
- `refactor:` - Code restructuring without behavior change
- `test:` - Adding or updating tests
- `docs:` - Documentation only
- `i18n:` - Translation updates
- `chore:` - Maintenance tasks

### Examples:
```
feat: add equivalence bounds plot

fix: correct CI calculation in paired t-test

test: cover missing values in descriptives table

refactor: extract common validation logic

i18n: update translation files
```

## Commit Workflow

### 0. Ensure on feature branch:
```bash
# Check current branch
git branch

# If on master, create feature branch
git checkout -b feature/descriptive-name
```

### 1. Before committing:
```bash
# Run full test suite
Rscript --no-init-file -e 'source(".agents/r-preamble.R"); agentTestAll()'

# Check git status
git status

# Review changes
git diff
```

### 2. Stage specific files:
```bash
# Stage specific files (preferred)
git add R/equivalenceonesamplettest.R
git add tests/testthat/test-equivalenceonesamplettest.R

# Avoid staging everything unless you're certain
# git add -A  # Be careful with this
```

### 3. Commit locally:
```bash
git commit -m "feat: add descriptives table"
```

**Local commits are OK. Pushing to remote requires human approval.**

## Pre-Commit Requirements

Before every commit, go through this list:
- ✅ The change is finished. Name anything left over in the final message, with what blocks it (a maintainer decision, a hard failure, a missing permission)
- ✅ All tests ran and pass (`jaspTools::agentTestAll()`); report the real results
- ✅ Failures are fixed in the source, never by weakening an expectation or refreshing a snapshot
- ✅ New and changed snapshots are reviewed by the user, and no candidates (`_snaps/**/*.new.*`) are staged
- ✅ `NEWS.md` has an entry if users notice the change
- ✅ R code, QML and translations are consistent
- ✅ For a larger change, or one that alters results: a reviewer with fresh context has read the diff (a read-only subagent given the intent and the diff, or a person), and valid findings are fixed
- ✅ You are on a feature branch, not `master`
- ✅ No unintended files staged (.env, credentials, etc.)
- ✅ Commit message is concise and descriptive
- ✅ Changes are focused and related

## Branch Strategy

- **Main branch:** `master`
- **NEVER work directly on `master` branch**
- **ALWAYS create a feature branch for any changes:**
  ```bash
  git checkout -b feature/descriptive-name
  ```
- Branch naming conventions:
  - `feature/description` - New features or analyses
  - `fix/description` - Bug fixes
  - `refactor/description` - Code restructuring
  - `test/description` - Test updates

## Pull Request Guidelines

**CRITICAL: NEVER push to remote, create PRs, or merge without explicit human approval.**

Human must review all local changes before they go online.

When human approves creating a PR:
1. Ensure all tests pass locally first
2. Keep PR scope focused and small, and link the issue it solves
3. Use concise PR title (same style as commits)
4. Summarize changes in bullet points
5. Note any breaking changes
6. Wait for human to review the PR description before posting

## What NOT to Commit

- ❌ `.Rhistory`, `.RData`, `.Rproj.user/`
- ❌ Test artifacts or temporary files, such as snapshot candidates (`*.new.*`)
- ❌ Hand edits of generated files (`R/*Wrapper.R`, `man/`, translations)
- ❌ Personal IDE settings
- ❌ Large data files
- ❌ Credentials or API keys
- ❌ Agent files other than `AGENTS.md` (they are git-ignored; never `git add -f` them)

## CI/CD Integration

- `.github/workflows/unittests.yml` tests pull requests and `master`, on macOS, Windows and Linux. Tests must pass for a PR to be merged; only the job with the newest packages may fail
- After a merge, CI commits to `master`: the next patch version in `DESCRIPTION` and, where needed, new R wrappers. Pull before you create a branch
- Translation workflows run weekly

## Git Safety

- **NEVER** work directly on `master` branch - always use feature branches
- **NEVER** push to remote without explicit human approval
- **NEVER** create pull requests without explicit human approval
- **NEVER** merge changes without explicit human approval
- **NEVER** force push to any branch
- **NEVER** amend published commits
- **NEVER** skip hooks unless explicitly needed
- **NEVER** commit without running tests first

**Human must approve all changes before they go online.**

## Common Git Commands

```bash
# Check current branch
git branch

# Create and switch to feature branch
git checkout -b feature/description

# Check status
git status

# View changes
git diff
git diff --staged

# Stage specific files
git add <file>

# Commit locally (OK to do without approval)
git commit -m "message"

# View recent commits
git log --oneline -5

# View commit history with graph
git log --graph --oneline --all -10

# === REQUIRE HUMAN APPROVAL BEFORE RUNNING: ===

# Push to remote (WAIT FOR APPROVAL)
git push origin feature/description

# Pull latest changes (usually safe, but confirm first)
git pull origin master
```

## Handling Test Failures

If CI tests fail after human has pushed:
1. Check GitHub Actions output. Artifacts whose name starts with `snapshot-diffs` hold changed plot images
2. Reproduce failure locally. If it fails only on one platform, look for a numerical difference first (see [testing-instructions.md](testing-instructions.md))
3. Fix the issue
4. Run tests to confirm fix
5. Commit locally
6. Ask human for approval to push fix

## Translation Commits

Translation updates are handled automatically:
- Weblate integration updates translation files
- Automated commits from translation workflow
- Don't manually edit translation files unless necessary
