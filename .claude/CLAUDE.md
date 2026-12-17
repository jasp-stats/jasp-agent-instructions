@../AGENTS.md

## Turn Discipline (Claude Code hooks)

Two `Stop` hooks in `.claude/settings.json` run at the end of every turn:

1. **Self-check** - blocks once, feeds back a checklist: finish the whole task,
   name any outstanding item with its blocker, run tests for real, never weaken
   an expectation or refresh a snapshot to pass, commit on a feature branch.
2. **Independent audit** - `.claude/hooks/stop-audit.py` sends a structured
   brief of the turn (task, preceding turns, hook feedback, every assistant
   statement, a complete tool ledger, the final message) to a separate
   `claude -p` session that answers PASS or BLOCK. Because the ledger is
   complete, an absent test run is itself a finding.

Needs the Claude CLI logged in. It fails open, so read
`.claude/logs/stop-audit.log` rather than reading silence as a pass.

## Advisor

Stuck on something hard? `.claude/skills/advisor/` consults a stronger model
with read-only access to the repo. For genuinely hard problems only - a bug
chased over several attempts, a reactive/state puzzle, a result that will not
reconcile. Not for syntax or API lookups.
