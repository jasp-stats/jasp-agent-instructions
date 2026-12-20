# JASP Agent Instructions

Shared instructions for AI coding assistants (Claude Code, Codex and others that read `AGENTS.md`) working on JASP modules.

The modules do not contain these files. Git hooks copy them into each checkout of a module, where they are git-ignored.

## Setup

Run once per machine (on Windows in Git Bash), and keep the clone where it is:

```bash
git clone https://github.com/jasp-stats/jasp-agent-instructions
sh jasp-agent-instructions/install.sh path/to/your/modules
```

It first asks where R and JASP are, so that agents can use them, and writes the answers to `this-computer.md` in this folder. That file is git-ignored, and every module gets its content. Edit it at any time, also to add other things that agents should know about this computer:

```
- Rscript: `C:/Program Files/R/R-4.5.2/bin/Rscript.exe`
- JASP: `C:/Program Files/JASP/JASPDesktop.exe`
- JASP development build: `D:/JASP-nightly/JASPDesktop.exe`
```

- **Rscript** must be the R version of the modules' `renv.lock`, now 4.5, with renv in your personal library: `install.packages("renv")`. Version 1.2.3 of renv does not work.
- **JASP development build** is optional. With one, agents can load a module into JASP and test it there without your help. The easiest is a [nightly](https://static.jasp-stats.org/Nightlies/).
- **qmllint** is optional. Agents check QML syntax with it when it is on `PATH`.
- **GITHUB_PAT** should be set if you work on several modules. Without a token, GitHub allows 60 requests per hour, and setting up one module can use most of them.

`install.sh` adds a `post-checkout` and a `post-merge` hook to your git template folder (`init.templateDir`, `~/.git-templates` if unset), which every new clone copies, and to the existing modules in the folders you name. `--no-template` changes only those modules. It never changes hooks of your own and does not work with `core.hooksPath`; it then prints the line to add to your hooks.

From then on a clone, pull, branch switch or new worktree of a JASP module deploys the files:

- A file that the module has committed is never touched, so older branches that still contain agent files keep working.
- A copy that you changed is kept and reported. Make lasting changes in this repository instead.
- While this clone is on `main`, it updates itself at most once a day, in the background. The next deployment uses the result.
- A pull that brings nothing new runs no hook. To get the newest files at once, run `git pull` here and then `sh deploy.sh path/to/module`.

Where no hooks run, such as containers and cloud agents, run `sh jasp-agent-instructions/deploy.sh path/to/module` after cloning.

To diagnose a checkout, run `sh jasp-agent-instructions/deploy.sh --status path/to/module`. It checks the hooks, compares deployed files with the local instructions index, and reports configured program paths and optional `qmllint`. It does not update files, install packages, run R or start JASP. Run `setup.R` separately to verify R readiness.

**Personal files:** git itself overwrites an ignored file when you switch to an older branch that has committed a file of the same name, for example `.claude/settings.local.json` in jaspBFF. Keep a copy, or use a separate worktree for such branches. The same happens to your own `AGENTS.md` in a module that ignored that file until now (jaspClassicalTests): move it away before you pull the change that adds the module's `AGENTS.md`.

## What is deployed

| File here | Copy in the module | Used by |
| --------- | ------------------ | ------- |
| `AGENTS.md` | `.agents/AGENTS.md` | all |
| `.agents/setup.R`, `.agents/r-preamble.R` | same place | all, to call R |
| `.agents/rules/` | same place | all, for the files that they change. Claude Code loads them by itself |
| `.agents/guides/` | same place | all, when a change is about the subject of a guide |
| `.agents/skills/` | same place | all |
| `this-computer.md` | at the end of `.agents/AGENTS.md` | all |
| `.agents/rules/`, `.agents/skills/` | also `.claude/rules/`, `.claude/skills/` | Claude Code, which does not look in `.agents/` |
| `.claude/CLAUDE.md` | same place, one line that imports the module's `AGENTS.md` | Claude Code |

**`AGENTS.md` in the main folder of a module belongs to the module.** It is committed, changes together with the code, and holds only what is true for that module alone. Every tool starts there, and its first paragraph sends them to `.agents/AGENTS.md`. Claude Code follows it as an import, other tools by reading the file. Keep its wording: with a shorter one, Codex often read only parts of the file.

Personal rules, paths, permissions, models and hooks belong in your own files: `~/.claude/CLAUDE.md` and `~/.claude/settings.json` for Claude Code, `~/.codex/AGENTS.md` and `~/.codex/config.toml` for Codex. For one module only, use `CLAUDE.local.md` and `.claude/settings.local.json`; both are git-ignored.

## Adding a module

On a new branch from the module's default branch:

```bash
sh path/to/jasp-agent-instructions/add-module.sh path/to/module
```

This needs a checkout without local changes and without an ignored `AGENTS.md` of your own. It makes up to two commits: the first removes the agent files that the module has committed, if any, the second ignores them, excludes them from the R package and adds an `AGENTS.md` for the module's own notes. If the removed files say something that holds only for this module, add it to the new `AGENTS.md`.

- The line `# JASP agent files: ...` in `.gitignore` switches deployment on. `module-files/gitignore` is the only list of these files. It also has the files of other tools (Copilot, Gemini, Cursor, Windsurf), which are not deployed but should not be committed either.
- An open pull request that changes agent files conflicts with the first commit, or silently adds new ones. Move its changes here, and check the merged branch: `git ls-files -ci --exclude-standard` must not list agent files.

## Pilot the pull request check

For a trial, copy [the template](module-files/pull_request_template.md) into a module at `.github/pull_request_template.md`, or merge its test section into the existing template. It asks for the reasons and evidence that a diff cannot supply. Remove the protected section when it does not apply.

Run the optional Python 3 check from the module root, using the common ancestor of the PR and its target. Set `target_branch` to the upstream target ref. Both commits must be available locally.

```bash
base=$(git merge-base "$target_branch" HEAD) && python3 path/to/check-pr.py "$base" HEAD
```

The check compares committed paths without rename detection. A move shows both the deletion and addition. It reads package names only if `renv.lock` changed. It needs no R, network or third-party packages.

- **Fail** on added or changed agent files covered by [the ignore list](module-files/gitignore), committed snapshot candidates, new unclassified test scripts, or additions of jaspTools, jaspSyntax, testthat or vdiffr to renv.lock. Existing entries are grandfathered.
- **Review** protected or unclassified files, deleted regression files, and changes to generated files or exports. Reviewers assess intent and evidence.
- **NEWS and version review** R, QML, JavaScript and native source changes prompt a reminder if NEWS.md was neither added nor modified. Generated R wrappers are excluded. Pass `--bug-fix` for analysis fixes to check a single patch increment (a missing fourth number counts as zero). Changes to the first three numbers always prompt confirmation. These heuristics cannot verify the content of a note or human approval.
- **CI changes** Additions, modifications and deletions under `.github/workflows/`, `.github/actions/` or any supported `CODEOWNERS` path fail by default. A maintainer or an agent acting at their request can mark an intentional PR with `ci-change` (locally `--ci-change`). The check still lists each change for review. The label persists across pushes and does not prove approval. Require code owner review and dismiss stale approvals in repository rules.
- **CI pilot** Use a trusted copy of the checker and its ignore list in an existing job with the two commits available. The PR template is static. Include the check output in the job log. No workflow is installed by `add-module.sh`.

Run `python3 test-check-pr.py` to test these rules on a disposable repository.

## How agents run R

Agents call `Rscript`. Once per checkout, `setup.R` installs the packages of the module, in the versions of `renv.lock`, into its renv library, and the packages for testing into a library that all modules share (`tools::R_user_dir("jasp-agents", "cache")`). With `--update` it also updates jaspTools and jaspSyntax:

```bash
Rscript --no-init-file .agents/setup.R
```

After that, every call starts with the preamble:

```bash
Rscript --no-init-file -e 'source(".agents/r-preamble.R"); agentTestAll()'
```

You can use both yourself. `agentRunAnalysis()` prints the results of an analysis as short text, and `showToUser(results)` opens them in your browser.

## Skills

- **fix-bug**: from the report of a bug to the pull request, with linked issues, regression test and consequences.
- **test-in-jasp**: running the module in the real JASP, over RPC or its MCP server.

In Codex, invoke them with `$fix-bug` and `$test-in-jasp`.

## Changing the Instructions

- Only instructions and workflows that everyone should follow belong here. Hooks, permissions, models and paths are personal choices, and text about one module belongs in that module's `AGENTS.md`.
- Each text exists once. Edit `AGENTS.md` and `.agents/`; the copies in `.claude/` are generated.
- Agents load only what they need. `AGENTS.md` is read in every session, so it has what every change needs, in about 5 KB. `rules/` are for what every change to a kind of file needs, and start with a `paths:` list: without it, Claude Code loads them always. Everything else is in `guides/` or `skills/`. Link new files in `AGENTS.md`.
- `deploy.sh` deploys committed and staged files, so `git add` is enough to try a change in a module.
- Run `sh test-deploy.sh` after changing a script.

## Contributing

1. Create a pull request with your proposed changes
2. Assign either **@fbartos** or **@vandenman** as reviewers
