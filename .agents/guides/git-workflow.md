# Commits and Pull Requests

## Before you start

Identify the remote for `jasp-stats/<module>` with `git remote -v` and its default branch with `git remote show <remote>`. Fetch it. For new work, branch from `<remote>/<default>` using `fix/`, `feature/`, `refactor/`, `test/` or `docs/`. Preserve existing work. Never commit directly to the default branch.

## Versioning and NEWS

Use `Package:` and `Version:` from `DESCRIPTION`. Treat a missing fourth component as zero, so the first fix to `0.99.1` gives `0.99.1.1`.

| Change | Version rule | Example |
|---|---|---|
| Bug fix | Increment the fourth component once per fix, including when several reports share one cause. | `0.99.1.9` → `0.99.1.10` |
| Beta, on explicit human request | Increment the third component and reset the fourth. | `0.99.1.10` → `0.99.2.0` |
| Module release, on explicit human request | Increment the second component and reset both following components. | `0.99.2.3` → `0.100.0.0` |

For each fix or other user-visible change, add a short bullet under `# <moduleName> (development version)` in `NEWS.md`. Reuse the heading or create it after any preamble and before the latest version. Create the file if missing. Use `## Added`, `## Changed`, `## Fixed` or `## Deprecated / Removed` and link the issue when available. Patches share the development section.

When preparing a requested beta or release, move the following notes under one `# <moduleName> <newVersion>` heading matching `DESCRIPTION`.

- **Beta** — development notes and any patch notes since the previous beta or module release.
- **Module release** — development notes and all beta and patch notes since the previous module release.

Merge matching categories, keep each change and issue link once, and remove the superseded headings. Preserve earlier release history. The next change starts a fresh development section.

## Commits

Commit each finished change locally. Give it one purpose. Use a short first line (about 70 characters) starting with `feat`, `fix`, `refactor`, `test`, `docs`, `i18n` or `chore`. Explain why in the body if needed.

```
fix: use Welch df for CI of mean difference

The CI used Student df even when only Welch was selected.

Fixes jasp-stats/jasp-issues#1234
```

Before committing, check the following.

- Run targeted tests. Fix regressions, document pre-existing failures and leave pending snapshots for review.
- Remove debug code. Check that R, QML, `$dependOn()`, translations and `NEWS.md` agree.
- Stage files by name. Exclude snapshot candidates (`*.new.*`), manual edits to generated files, deployed agent files, user data, credentials and personal settings.
- Commit approved [protected test changes](../rules/testing-instructions.md#protected-tests) separately with their rationale.
- For large changes or changes to results, have a person or read-only subagent review the diff independently.

## Briefing and pull request

Brief the user and complete [snapshot review](../rules/testing-instructions.md#snapshot-review). Run the full suite on the final state. Resolve unexpected failures before asking about a pull request.

Use the module's pull request template when available. Cover these points in the briefing and pull request.

- What changed, why, and which issues it fixes.
- Consequences for users, including changed results and anything still uncertain.
- Tests run, results, baseline failures and checks you could not complete.
- Changed snapshots, their test groups and who accepted them.
- `Changed protected tests` with the required evidence, if applicable.

Keep each pull request to one subject. In public, refer to `INTERNAL-jasp` issues by number only. Show the user the proposed text. Get explicit approval for each push, pull request and merge. Never force-push a shared branch.

## Pull request labels

When opening a module pull request, apply the label for its main purpose in the target repository. Verify the label on GitHub and preserve unrelated labels.

| Change | Label |
|---|---|
| Bug fix | `bug` |
| New feature | `enhancement` |
| Documentation change | `documentation` |
| CI maintenance | `ci-change` |

Apply `ci-change` only for intentional CI or code ownership changes requested by a maintainer. The label persists across pushes and does not replace code owner review.

## After the Pull Request

- `unittests.yml` runs the tests on macOS, Windows and Linux with the packages of `renv.lock`. Only its job with the newest packages may fail. If a test fails on one platform only, look for a numerical difference first. Artifacts named `snapshot-diffs*` hold changed plots.
- `i18nCheck.yml` checks translations. Look for NEWS reminders in the module PR check summary or the legacy reminder workflow.
- After a merge, fetch upstream and check the resulting module version and generated wrappers.
