# Commits and Pull Requests

## Before you start

Identify the remote for `jasp-stats/<module>` with `git remote -v` and its default branch with `git remote show <remote>`. Fetch it. For new work, branch from `<remote>/<default>` using `fix/`, `feature/`, `refactor/`, `test/` or `docs/`. Preserve existing work. Never commit directly to the default branch.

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

## After the Pull Request

- `unittests.yml` runs the tests on macOS, Windows and Linux with the packages of `renv.lock`. Only its job with the newest packages may fail. If a test fails on one platform only, look for a numerical difference first. Artifacts named `snapshot-diffs*` hold changed plots.
- `i18nCheck.yml` checks translations, and `remind-news.yml` asks for an entry in `NEWS.md`.
- After a merge, fetch the upstream branch to pick up CI's version and wrapper updates.
