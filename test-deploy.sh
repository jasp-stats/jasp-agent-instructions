#!/bin/sh
# Tests install.sh and deploy.sh in a temporary folder with its own git config.
#
#   sh test-deploy.sh

src=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "${tmp:?}"' EXIT
HOME=$tmp/home GIT_CONFIG_GLOBAL=$tmp/home/.gitconfig GIT_CONFIG_NOSYSTEM=1
export HOME GIT_CONFIG_GLOBAL GIT_CONFIG_NOSYSTEM
mkdir "$HOME"
git config --global user.name test
git config --global user.email test@example.invalid
git config --global init.defaultBranch master
git config --global core.autocrlf false
cd "$tmp" || exit 1

failed=0
check() { # check "description" command...
  what=$1; shift
  if "$@" >/dev/null 2>&1; then echo "ok    $what"; else echo "FAIL  $what"; failed=1; fi
}
deployed() { [ -f "$1/AGENTS.md" ] && grep -q '^## Agent Files' "$1/AGENTS.md" && [ -f "$1/.claude/rules/r-instructions.md" ]; }
clean() { [ -z "$(git -C "$1" status --porcelain)" ]; }
absent() { [ ! -e "$1" ]; }

# A source of its own, so that the test can commit to it.
cp -R "$src" source
rm -rf source/.git
git init -q source
mkdir -p source/modules/jaspTest
echo 'Text for jaspTest only.' > source/modules/jaspTest/AGENTS.md
git -C source add -A
git -C source commit -qm source

# A module with committed agent files, as the modules are today.
git init -q upstream
(
  cd upstream || exit
  mkdir -p inst .claude
  echo 'Package: jaspTest' > DESCRIPTION
  touch inst/Description.qml
  echo old > AGENTS.md
  echo old > .claude/CLAUDE.md
  mkdir -p .github/instructions .github/workflows
  echo old | tee CLAUDE.md codex.toml > .github/instructions/r.instructions.md
  touch .github/workflows/unittests.yml
  git add -A
  git commit -qm tracked
  git branch before
)

sh source/install.sh >/dev/null
git clone -q upstream pulled 2>/dev/null
git clone -q upstream rebased 2>/dev/null
check "committed files are left alone"            grep -qx old pulled/AGENTS.md
check "nothing is added before the module opts in" clean pulled

(
  cd upstream || exit
  block=$tmp/source/module-files/gitignore # the commands in README.md
  git ls-files -ci --exclude-from="$block" | git rm -q --pathspec-from-file=-
  git commit -qm removed
  cat "$block" >> .gitignore
  git add .gitignore
  git commit -qm ignored
)

check "only the agent files are removed"  test "$(git -C upstream ls-files | tr '\n' ' ')" = ".github/workflows/unittests.yml .gitignore DESCRIPTION inst/Description.qml "

git -C pulled pull -q --ff-only 2>/dev/null
check "pull deploys"                    deployed pulled
check "pull leaves status clean"        clean pulled
check "module text is appended"         grep -q 'Text for jaspTest only' pulled/AGENTS.md
check "skills for Codex"                test -f pulled/.agents/skills/advisor/SKILL.md
mkdir -p pulled/.github/instructions
echo mine | tee pulled/CLAUDE.md pulled/.github/copilot-instructions.md > pulled/.github/instructions/r.instructions.md
sh source/deploy.sh pulled 2>/dev/null
check "own agent files are ignored"     clean pulled
check "own agent files are kept"        test "$(cat pulled/CLAUDE.md pulled/.github/copilot-instructions.md pulled/.github/instructions/r.instructions.md | grep -cx mine)" = 3

echo local > rebased/local.txt
git -C rebased add local.txt
git -C rebased commit -qm local
git -C rebased pull -q --rebase 2>/dev/null
check "pull --rebase deploys"           deployed rebased
check "pull --rebase leaves status clean" clean rebased

git clone -q upstream cloned 2>/dev/null
check "clone deploys"                   deployed cloned
check "clone leaves status clean"       clean cloned
git -C cloned worktree add -q -b other ../worktree 2>/dev/null
check "new worktree deploys"            deployed worktree

git -C cloned checkout -q -b before origin/before 2>/dev/null
check "older branch gets its own files back" grep -qx old cloned/AGENTS.md
check "older branch has no leftovers"   clean cloned
git -C cloned checkout -q master 2>/dev/null
check "switching back deploys again"    deployed cloned

echo edited >> cloned/.claude/rules/r-instructions.md
(cd source && echo 'New rule.' >> .claude/rules/r-instructions.md && echo 'New table rule.' >> .claude/rules/jasp-tables.md &&
  git rm -q .claude/rules/jasp-plots.md && git add -A && git commit -qm update)
sh source/deploy.sh cloned 2> message
check "update reaches unchanged files"  grep -q 'New table rule' cloned/.claude/rules/jasp-tables.md
check "file dropped from the source is removed" absent cloned/.claude/rules/jasp-plots.md
check "local edit is kept"              grep -qx edited cloned/.claude/rules/r-instructions.md
check "local edit is reported"          grep -q 'kept locally changed: .claude/rules/r-instructions.md' message
rm cloned/.claude/rules/r-instructions.md
sh source/deploy.sh cloned 2>/dev/null
check "deleted copy comes back updated" grep -q 'New rule' cloned/.claude/rules/r-instructions.md
check "second run does nothing"         test -z "$(sh source/deploy.sh cloned 2>&1)"

git clone -q source copy
(cd source && echo 'Newest rule.' >> AGENTS.md && git commit -qam newest)
sh copy/deploy.sh cloned 2>/dev/null
for i in 1 2 3 4 5 6 7 8 9 10; do grep -q 'Newest rule' copy/AGENTS.md && break; sleep 1; done
check "source updates itself in the background" grep -q 'Newest rule' copy/AGENTS.md
(cd source && echo 'Too new.' >> AGENTS.md && git commit -qam newer)
sh copy/deploy.sh cloned 2>/dev/null
sleep 3
check "but only once a day"             test "$(git -C copy log -1 --format=%s)" = newest

git init -q plain
(cd plain && echo x > x && git add x && git commit -qm x && git checkout -q -b y)
check "other repositories are ignored"  absent plain/AGENTS.md

git init -q --template= old-clones/jaspOld
(cd old-clones/jaspOld && git pull -q ../../upstream master)
check "clone without hooks has no files" absent old-clones/jaspOld/AGENTS.md
mkdir -p old-clones/jaspOld/.git/hooks
echo '#!/bin/sh' > old-clones/jaspOld/.git/hooks/post-merge
sh source/install.sh --no-template old-clones > /dev/null 2> message
check "install covers existing clones"  deployed old-clones/jaspOld
check "another hook is not overwritten" test "$(cat old-clones/jaspOld/.git/hooks/post-merge)" = '#!/bin/sh'
check "another hook is reported"        grep -q 'another hook is there' message

mv source moved
git -C cloned checkout -q -b third 2> message
check "git works when the source is gone" test "$(git -C cloned branch --show-current)" = third
check "missing source is reported"      grep -q 'run install.sh again' message

[ "$failed" = 0 ] && echo "all passed"
exit "$failed"
