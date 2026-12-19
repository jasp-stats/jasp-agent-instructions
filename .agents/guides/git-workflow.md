# Commits and Pull Requests

## Before You Start

Work on a branch from the current `master`: `git fetch`, then `git switch -c fix/<short-description> origin/master`. Names start with `fix/`, `feature/`, `refactor/`, `test/` or `docs/`. Never commit to `master`.

## Commits

Commit locally whenever a part is finished. One commit has one purpose. Add files by name, not with `git add -A`.

```
fix: use Welch df for CI of mean difference

CI used the Student df also when only Welch was selected.

Fixes jasp-stats/jasp-issues#1234
```

- The first line has a type (`feat`, `fix`, `refactor`, `test`, `docs`, `i18n`, `chore`) and says what changes, in up to about 70 characters.
- The text below says why: the cause of a bug, the reason for a choice, what users will notice. Leave it out if the first line says it all.
- Changed protected tests go into a commit of their own, with the reason.

Before each commit:

- All tests ran. Failures are fixed in the code, not in the tests.
- Debugging code is gone, and R code, QML form, `$dependOn()`, translations and `NEWS.md` agree with each other.
- Nothing is staged that does not belong there: snapshot candidates (`*.new.*`), generated files that you edited by hand, agent files other than `AGENTS.md` (never `git add -f` them), data of users, credentials, personal settings.
- For a larger change, or one that alters results: somebody who did not write it has read the diff, a person or a read-only subagent that gets the purpose and the diff.

## Briefing and Pull Request

When the work is done, brief the user, and let them approve new and changed snapshots in the [review page](../rules/testing-instructions.md#5-new-and-changed-snapshots). With no snapshot pending, ask whether to open a pull request. **Never push, open or merge one without their explicit approval**, and never force-push a branch that others use.

The briefing and the pull request have the same content:

- what changes and why, in a few bullet points, with links to the issues it solves (`Fixes jasp-stats/jasp-issues#1234`);
- what users will notice, and results that change;
- consequences that were examined, and what could not be checked;
- snapshots that changed, and who accepted them: the user in the review page, or the agent because they asked for it;
- `Changed protected tests`: file, old and new result, reason, evidence. Leave the heading out if there are none;
- the result of the tests.

Pull requests are public. Issues in `INTERNAL-jasp` get at most their number. Keep one pull request to one subject, and show the user its text before you post it.

## After the Pull Request

- `unittests.yml` runs the tests on macOS, Windows and Linux with the packages of `renv.lock`. Only its job with the newest packages may fail. If a test fails on one platform only, look for a numerical difference first. Artifacts named `snapshot-diffs*` hold changed plots.
- `i18nCheck.yml` checks translations, and `remind-news.yml` asks for an entry in `NEWS.md`.
- After a merge, CI commits to `master` (version number, R wrappers), so fetch before you start new work.
