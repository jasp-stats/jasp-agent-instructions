# JASP Agent Instructions

Shared instructions for AI coding assistants (Claude Code, OpenAI Codex CLI) working on JASP modules.

The modules do not contain these files. Git hooks copy them into each checkout of a module, where they are git-ignored.

## Setup

Run once per machine (on Windows in Git Bash), and keep the clone where it is:

```bash
git clone https://github.com/jasp-stats/jasp-agent-instructions
sh jasp-agent-instructions/install.sh path/to/your/modules
```

`install.sh` adds a `post-checkout` and a `post-merge` hook to your git template folder (`init.templateDir`, `~/.git-templates` if unset), which every new clone copies, and to the existing modules in the folders you name. `--no-template` changes only those modules. It never changes hooks of your own and does not work with `core.hooksPath`; it then prints the line to add to your hooks.

From then on a clone, pull, branch switch or new worktree of a JASP module deploys the files:

- A file that the module has committed is never touched, so older branches that still contain agent files keep working.
- A copy that you changed is kept and reported. Make lasting changes in this repository instead.
- While this clone is on `main`, it updates itself at most once a day, in the background. The next deployment uses the result.
- A pull that brings nothing new runs no hook. To get the newest files at once, run `git pull` here and then `sh deploy.sh path/to/module`.

Where no hooks run, such as containers and cloud agents, run `sh jasp-agent-instructions/deploy.sh path/to/module` after cloning.

**Personal files:** git itself overwrites an ignored file when you switch to an older branch that has committed a file of the same name, for example `.claude/settings.local.json` in jaspBFF. Keep a copy, or use a separate worktree for such branches. The same happens to your own `AGENTS.md` in a module that ignored that file until now (jaspClassicalTests): move it away before you pull the change that adds the module's `AGENTS.md`.

## What is deployed

| File here | Copy in the module | Used by |
| --------- | ------------------ | ------- |
| `AGENTS.md` | `.claude/CLAUDE.md`, which also imports the module's own `AGENTS.md` | Claude Code |
| `AGENTS.md` | `AGENTS.override.md`, followed by a copy of the module's own `AGENTS.md` | Codex, which reads it instead of `AGENTS.md` |
| `.claude/rules/`, `.claude/*.R` | same place | all |
| `.claude/skills/` | `.claude/skills/` and `.agents/skills/` | Claude Code and Codex |

**`AGENTS.md` in the module belongs to the module.** It is committed, changes together with the code, and holds only what is true for that module alone. Codex and other tools that know `AGENTS.md` read it also without this setup, Claude Code only with it. After changing it, Codex sees the new text once `deploy.sh` has run again.

Personal rules, paths, permissions, models and hooks belong in your own files: `~/.claude/CLAUDE.md` and `~/.claude/settings.json` for Claude Code, `~/.codex/AGENTS.md` and `~/.codex/config.toml` for Codex. For one module only, use `CLAUDE.local.md` and `.claude/settings.local.json`; both are git-ignored.

## Adding a module

On a new branch from the module's default branch:

```bash
sh path/to/jasp-agent-instructions/add-module.sh path/to/module
```

This needs a checkout without local changes and without an ignored `AGENTS.md` of your own. It makes up to two commits: the first removes the agent files that the module has committed, if any, the second ignores them, excludes them from the R package and adds an `AGENTS.md` for the module's own notes. If the removed files say something that holds only for this module, add it to the new `AGENTS.md`.

- The line `# JASP agent files: ...` in `.gitignore` switches deployment on. `module-files/gitignore` is the only list of these files. It also has the files of other tools (Copilot, Gemini, Cursor, Windsurf), which are not deployed but should not be committed either.
- An open pull request that changes agent files conflicts with the first commit, or silently adds new ones. Move its changes here, and check the merged branch: `git ls-files -ci --exclude-standard` must not list agent files.

## Prerequisites

For AI agents to function properly with JASP modules, ensure the following:

### System PATH Requirements

- **Rscript**: Must be accessible from PATH; agents call R directly
- **renv**: Must be in your personal R library. Version 1.2.3 does not work: `renv::restore()` stops with "dependency failed"
- **qml**: Qt's qml tools (specifically `qmllint`) must be on PATH for QML validation and linting

### R Setup

Run once per checkout:

```bash
Rscript --no-init-file -e 'source(".claude/session_startup.R")'
```

This restores dependencies via `renv::restore()`, installs the module and
jaspTools in the project library, and fetches the files jaspTools needs.
jaspBase stays at the version in `renv.lock`.

Set `GITHUB_PAT` first if you set up several modules: without it, GitHub allows
60 requests per hour, and one setup can use them all.

Thereafter agents call R directly. Every `Rscript` call is a fresh process, so
each one sources the shared bootstrap:

```bash
Rscript --no-init-file -e 'source(".claude/r-preamble.R"); agentTestAll()'
```

## Skills

- **fix-debug-analysis**: debugging analyses through code inspection and `saveRDS` state capture.
- **test-in-jasp**: running the module in the real JASP Desktop over its RPC interface.

In Codex, invoke them with `$fix-debug-analysis` and `$test-in-jasp`.

## Changing the Instructions

- Only instructions and workflows that everyone should follow belong here. Hooks, permissions, models and paths are personal choices, and text about one module belongs in that module's `AGENTS.md`.
- Each text exists once. Edit `AGENTS.md`, `.claude/rules/` or `.claude/skills/`; the other copies are generated.
- A rule that concerns only some files starts with a `paths:` list. Link new rules in `AGENTS.md`.
- `deploy.sh` deploys committed and staged files, so `git add` is enough to try a change in a module.
- Codex reads at most 32 KiB of `AGENTS.override.md`. Keep `AGENTS.md` here below 20 KiB and put details in rules and skills.
- Run `sh test-deploy.sh` after changing a script.

## Contributing

This repository is continuously updated as instruction files are refined and best practices evolve.

To contribute:

1. Create a pull request with your proposed changes
2. Assign either **@fbartos** or **@vandenman** as reviewers
