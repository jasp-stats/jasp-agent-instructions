# JASP Agent Instructions

Shared instructions for AI coding assistants (Claude Code, OpenAI Codex CLI, GitHub Copilot) working on JASP modules.

The modules do not contain these files. Git hooks copy them into each checkout of a module, where they are git-ignored.

## Setup

Run once per machine (on Windows in Git Bash), and keep the clone where it is:

```bash
git clone https://github.com/jasp-stats/jasp-agent-instructions
sh jasp-agent-instructions/install.sh path/to/your/modules
```

`install.sh` adds a `post-checkout` and a `post-merge` hook to your git template folder (`init.templateDir`, `~/.git-templates` if unset), which every new clone copies, and to the existing modules in the folders you name. `--no-template` changes only those modules.

From then on a clone, pull, branch switch or new worktree of a JASP module deploys the files:

- Tracked files are never touched, so older branches that still contain agent files keep working.
- A copy that you changed is kept and reported. Make lasting changes in this repository instead.
- This clone pulls its own branch at most once a day, in the background. The next deployment uses the result.

Where no hooks run, such as containers and cloud agents, run `sh jasp-agent-instructions/deploy.sh path/to/module` after cloning.

## What is deployed

| File here | Copy in the module | Used by |
| --------- | ------------------ | ------- |
| `AGENTS.md`, followed by `modules/<module>/AGENTS.md` if there is one | `AGENTS.md` | all |
| `.claude/` | `.claude/` (`CLAUDE.md` imports `AGENTS.md`) | Claude Code; rules and R scripts by all |
| `.claude/skills/` | also `.agents/skills/`, `.github/skills/` | Codex, Copilot |
| `.claude/rules/*.md` | also `.github/instructions/*.instructions.md` | Copilot |
| `.codex/` | `.codex/` | Codex |

Personal Claude settings belong in `.claude/settings.local.json` in the module, which is never deployed.

## Adding a module

In the module, on a branch:

```bash
git rm -r --ignore-unmatch AGENTS.md codex.toml .claude .codex .agents .github/instructions .mcp.json .vscode/mcp.json
cat path/to/jasp-agent-instructions/module-files/gitignore >> .gitignore
cp path/to/jasp-agent-instructions/module-files/copilot-instructions.md .github/
```

Move text that concerns only this module to `modules/<module>/AGENTS.md` here first. The line `# JASP agent files` in `.gitignore` switches deployment on for the module. `.github/copilot-instructions.md` stays committed, because Copilot on github.com runs no hooks.

## Prerequisites

For AI agents to function properly with JASP modules, ensure the following:

### System PATH Requirements

- **Rscript**: Must be accessible from PATH; agents call R directly
- **python**: Required by the Claude Code Stop hooks and the advisor skill
- **qml**: Qt's qml tools (specifically `qmllint`) must be on PATH for QML validation and linting

### R Setup

Run once per checkout:

```bash
Rscript --no-init-file -e 'source(".claude/session_startup.R")'
```

This restores dependencies via `renv::restore()`, installs the module and
jaspTools, and configures `module.dirs`.

Thereafter agents call R directly. Every `Rscript` call is a fresh process, so
each one sources the shared bootstrap:

```bash
Rscript --no-init-file -e 'source(".claude/r-preamble.R"); agentTestAll()'
```

## Skills

- **fix-debug-analysis**: debugging analyses through code inspection and `saveRDS` state capture. In Codex, invoke it with `$fix-debug-analysis`.
- **advisor**: consults a stronger model on a hard problem.

## Safety Features

- `.claude/hooks/block-test-edits.js` stops Claude from editing files under `tests/`. `.claude/settings.json` also runs two `Stop` hooks, see `.claude/CLAUDE.md`.
- `.codex/rules/default.rules` gates shell commands in Codex, for example forbidding `git push --force`.

## Changing the Instructions

- Each text exists once. Edit `AGENTS.md`, `.claude/rules/` or `.claude/skills/`; the other copies are generated.
- A rule starts with `description:` and, if it concerns only some files, a `paths:` list. Link new rules in `AGENTS.md`.
- `deploy.sh` deploys committed and staged files, so `git add` is enough to try a change in a module.
- Run `sh test-deploy.sh` after changing `deploy.sh` or `install.sh`.

## Contributing

This repository is continuously updated as instruction files are refined and best practices evolve.

To contribute:

1. Create a pull request with your proposed changes
2. Assign either **@fbartos** or **@vandenman** as reviewers
