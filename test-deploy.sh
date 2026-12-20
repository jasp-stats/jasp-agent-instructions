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
exec < /dev/null # install.sh asks questions in a terminal

failed=0
check() { # check "description" command...
  what=$1; shift
  if "$@" >/dev/null 2>&1; then echo "ok    $what"; else echo "FAIL  $what"; failed=1; fi
}
deployed() { grep -q '^## Agent Files' "$1/.agents/AGENTS.md" && [ -f "$1/.agents/rules/r-instructions.md" ] && [ -f "$1/.claude/CLAUDE.md" ]; }
clean() { [ -z "$(git -C "$1" status --porcelain)" ]; }
absent() { [ ! -e "$1" ]; }
deploy() { sh source/deploy.sh "$1" 2> message; }

# A source of its own, so that the test can commit to it.
cp -R "$src" source
rm -rf source/.git source/this-computer.md
git init -q source
git -C source symbolic-ref HEAD refs/heads/main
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
  printf '^renv$' > .Rbuildignore
  echo AGENTS.md > .gitignore # must get in all the same
  mkdir -p .github/instructions .github/workflows
  echo old | tee CLAUDE.md codex.toml .claude/č.md > .github/instructions/r.instructions.md
  touch .github/workflows/unittests.yml
  git add -A -f
  git commit -qm tracked
  git branch before
)

sh source/install.sh >/dev/null
git clone -q upstream pulled 2>/dev/null
git clone -q upstream rebased 2>/dev/null
check "committed files are left alone"            grep -qx old pulled/AGENTS.md
check "nothing is added before the module opts in" clean pulled

check "conversion needs a branch of its own" sh -c '! sh source/add-module.sh upstream'
(
  cd upstream || exit
  git checkout -q -b convert
  git config core.autocrlf true && git config core.safecrlf true
  sh ../source/add-module.sh >/dev/null
  printf 'Text for jaspTest only.\r\n' >> AGENTS.md
  git commit -qam note
  git checkout -q master
  git merge -q convert
)
check "first commit only removes the agent files" test "$(git -C upstream diff --name-status convert~3 convert~2 | cut -f 1 | sort -u)" = D
check "and leaves the other files"      test "$(git -C upstream ls-tree -r --name-only convert~2 | tr '\n' ' ')" = ".Rbuildignore .github/workflows/unittests.yml .gitignore DESCRIPTION inst/Description.qml "
check "second commit ignores them"      test "$(git -C upstream diff --name-only convert~2 convert~1 | tr '\n' ' ')" = ".Rbuildignore .gitignore AGENTS.md "
check "old .Rbuildignore line survives" grep -qxF '^renv$' upstream/.Rbuildignore
check "second conversion is refused"    sh -c '! sh source/add-module.sh upstream'

git init -q private
(cd private && mkdir inst && touch inst/Description.qml && echo AGENTS.md > .gitignore && git add -A && git commit -qm x && git checkout -q -b convert && echo mine > AGENTS.md)
check "an ignored AGENTS.md is not committed" sh -c '! sh source/add-module.sh private'
check "and nothing changes"             sh -c '[ "$(cat private/AGENTS.md)" = mine ] && [ "$(git -C private rev-list --count HEAD)" = 1 ]'

git -C pulled pull -q --ff-only 2>/dev/null
check "pull deploys"                    deployed pulled
check "pull leaves status clean"        clean pulled
check "Claude imports the module notes" test "$(cat pulled/.claude/CLAUDE.md)" = '@../AGENTS.md'
check "which import the shared text"    grep -qF '@.agents/AGENTS.md' pulled/AGENTS.md
check "and keep the module's own text"  grep -q '^Text for jaspTest only' pulled/AGENTS.md
check "guides are not loaded by Claude" sh -c '[ -f pulled/.agents/guides/jasp-tables.md ] && ! grep -rq "# Tables" pulled/.claude'
# Resolve relative Markdown links from each deployed copy, including Claude's.
links_work() {
  for file in "$@"; do
    dir=${file%/*}
    for path in $(grep -oE '\]\([^)#]+\.md[)#]' "$file" | cut -c3- | tr -d ')#'); do
      case "$path" in http*) continue ;; esac
      [ -f "$dir/$path" ] || return 1
    done
  done
}
check "shared links resolve after deployment" links_work pulled/.agents/AGENTS.md pulled/.agents/rules/*.md pulled/.agents/guides/*.md pulled/.agents/skills/*/SKILL.md
check "Claude links resolve after deployment" links_work pulled/.claude/rules/*.md pulled/.claude/skills/*/SKILL.md
check "agents learn that no paths are set" grep -q "paths of R and JASP are not known.*source/this-computer.md" pulled/.agents/AGENTS.md
echo '- Rscript: `/opt/R/bin/Rscript`' > source/this-computer.md
deploy pulled
check "paths of this computer are deployed" test "$(tail -n 1 pulled/.agents/AGENTS.md)" = '- Rscript: `/opt/R/bin/Rscript`'
check "and not committed with the instructions" clean source
sh source/deploy.sh --status pulled > report
check "status finds both hooks"         test "$(grep -c ': configured$' report)" = 2
check "status checks configured paths"  grep -Fq '/opt/R/bin/Rscript' report
check "status finds current deployment" grep -q '0 to copy, 0 to remove, 0 kept, 0 tracked' report
cp pulled/.git/jasp-agent-files/manifest before-status
echo local >> pulled/.agents/AGENTS.md
rm pulled/.agents/setup.R
sh source/deploy.sh --status pulled > report
check "status identifies local edits"   grep -q 'Local edit or linked path: .agents/AGENTS.md' report
check "status identifies missing files" grep -q '1 to copy' report
check "status leaves edits alone"       grep -qx local pulled/.agents/AGENTS.md
check "status leaves missing files alone" absent pulled/.agents/setup.R
check "status leaves manifest alone"    cmp before-status pulled/.git/jasp-agent-files/manifest
rm pulled/.agents/AGENTS.md
deploy pulled
rm source/this-computer.md
check "Claude gets the same rules"      diff -r pulled/.agents/rules pulled/.claude/rules
check "Claude gets the same skills"     diff -r pulled/.agents/skills pulled/.claude/skills
check "nothing else is for Claude"      test "$(ls -A pulled/.claude | tr '\n' ' ')" = 'CLAUDE.md rules skills '
check "no warning about the module notes" sh -c '! sh source/deploy.sh pulled 2>&1 | grep -q "will not find"'
printf 'A new note.\r\n' > pulled/AGENTS.md
deploy pulled
check "missing link to the shared text is reported" grep -q 'will not find the shared instructions' message
check "changed notes stay a change to commit" test "$(git -C pulled status --porcelain)" = ' M AGENTS.md'
git -C pulled checkout -q AGENTS.md
mkdir -p pulled/.github/instructions
echo mine | tee pulled/CLAUDE.md pulled/.github/copilot-instructions.md > pulled/.github/instructions/r.instructions.md
deploy pulled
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

git init -q --template= first
(cd first && git pull -q ../upstream master && mkdir -p .agents/rules && echo mine > .agents/rules/r-instructions.md)
deploy first
check "file from before the first deployment is kept" grep -qx mine first/.agents/rules/r-instructions.md
check "and reported by name"            grep -q 'kept locally changed: .agents/rules/r-instructions.md' message

echo edited >> cloned/.agents/rules/r-instructions.md
(cd source && echo 'New rule.' >> .agents/rules/r-instructions.md && echo 'New form rule.' >> .agents/rules/qml-instructions.md &&
  git rm -q .agents/rules/jasp-module-architecture.md && git add -A && git commit -qm update)
deploy cloned
check "update reaches unchanged files"  grep -q 'New form rule' cloned/.agents/rules/qml-instructions.md
check "and the copies for Claude"       grep -q 'New form rule' cloned/.claude/rules/qml-instructions.md
check "file dropped from the source is removed" sh -c '[ ! -e cloned/.agents/rules/jasp-module-architecture.md ] && [ ! -e cloned/.claude/rules/jasp-module-architecture.md ]'
check "local edit is kept"              grep -qx edited cloned/.agents/rules/r-instructions.md
check "local edit is reported"          grep -q 'kept locally changed: .agents/rules/r-instructions.md' message

# A command that fails must not cost any file.
mkdir broken
for tool in git sort cut mv; do
  cat > broken/$tool <<'END'
#!/bin/sh
tool=${0##*/}
case " $tool $* " in *" $BROKEN "*) exit 1 ;; esac
PATH=${PATH#*:} exec "$tool" "$@"
END
  chmod +x broken/$tool
done
deploy_broken() { BROKEN=$1 PATH=$tmp/broken:$PATH sh source/deploy.sh cloned 2> message; }
content() { (cd cloned && find . -path ./.git -prune -o -type f -exec cat {} + | git hash-object --stdin); }
before=$(content)
for command in hash-object ls-files check-ignore checkout-index cut sort; do
  deploy_broken $command
  check "failing $command is reported"  grep -q 'nothing changed' message
  check "and changes nothing"           test "$(content)" = "$before"
done
git -C source rm -q --cached AGENTS.md
deploy cloned
check "missing shared AGENTS.md is reported" grep -q 'nothing changed' message
check "and changes nothing"             test "$(content)" = "$before"
git -C source add AGENTS.md

echo 'Second form rule.' >> source/.agents/rules/qml-instructions.md
git -C source add -A
deploy_broken .agents/rules/qml-instructions.md
check "file that cannot be written is reported" grep -q 'could not change: .agents/rules/qml-instructions.md' message
deploy cloned
check "and updated the next time"       grep -q 'Second form rule' cloned/.agents/rules/qml-instructions.md

rm cloned/.agents/AGENTS.md
mkdir cloned/.agents/AGENTS.md
echo mine > cloned/.agents/AGENTS.md/AGENTS.md
deploy cloned
check "folder in place of a file is kept" grep -qx mine cloned/.agents/AGENTS.md/AGENTS.md
check "and reported"                    grep -q 'kept locally changed:.* .agents/AGENTS.md' message
rm -r cloned/.agents/AGENTS.md

# Files behind a linked folder are not ours, whatever they contain.
deploy cloned
mv cloned/.claude elsewhere
ln -s "$tmp/elsewhere" cloned/.claude 2>/dev/null
[ -L cloned/.claude ] || { rm -rf cloned/.claude; cmd //c "mklink /J cloned\\.claude elsewhere" >/dev/null; } # Windows
check "linked folder is there"          test -L cloned/.claude
linked=$(find elsewhere -type f -exec cat {} + | git hash-object --stdin)
echo 'Third form rule.' >> source/.agents/rules/qml-instructions.md
git -C source add -A
deploy cloned
mv cloned/.gitignore ignores
deploy cloned
mv ignores cloned/.gitignore
check "files in a linked folder are left alone" test "$(find elsewhere -type f -exec cat {} + | git hash-object --stdin)" = "$linked"
rm cloned/.claude 2>/dev/null || cmd //c "rmdir cloned\\.claude"
mv elsewhere cloned/.claude
deploy cloned

rm cloned/.agents/rules/r-instructions.md
deploy cloned
check "deleted copy comes back updated" grep -q 'New rule' cloned/.agents/rules/r-instructions.md
check "second run does nothing"         test -z "$(sh source/deploy.sh cloned 2>&1)"

git clone -q upstream partial 2>/dev/null
(cd partial && git add -f .claude/rules/r-instructions.md && git commit -qm tracked && sed '/^\/.agents/d' .gitignore > x && mv x .gitignore)
deploy partial
check "committed agent file is reported" grep -q 'has committed them: .claude/rules/r-instructions.md' message
check "file that is not ignored is reported" grep -q 'does not ignore them: .*\.agents/r-preamble.R' message
check "and not deployed"                absent partial/.agents/rules
(cd partial && git checkout -q .gitignore && git rm -q inst/Description.qml)
deploy partial
check "files go when it is no module any more" absent partial/.claude/CLAUDE.md

git clone -q source copy
(cd source && echo 'Newest rule.' >> AGENTS.md && git commit -qam newest)
sh copy/deploy.sh cloned 2>/dev/null
for i in 1 2 3 4 5 6 7 8 9 10; do grep -q 'Newest rule' copy/AGENTS.md && break; sleep 1; done # background pull
check "source updates itself in the background" grep -q 'Newest rule' copy/AGENTS.md
(cd source && echo 'Too new.' >> AGENTS.md && git commit -qam newer)
sh copy/deploy.sh cloned 2>/dev/null
sleep 3
check "but only once a day"             test "$(git -C copy log -1 --format=%s)" = newest
rm copy/.git/jasp-agent-update
git -C copy checkout -q -b work
sh copy/deploy.sh cloned 2>/dev/null
check "and never on another branch"     absent copy/.git/jasp-agent-update
git -C copy checkout -q main
git -C copy remote set-url origin ../nowhere
sh copy/deploy.sh cloned 2>/dev/null
for i in 1 2 3 4 5 6 7 8 9 10; do [ -f copy/.git/jasp-agent-update.failed ] && break; sleep 1; done
check "failed update is reported"       sh -c 'sh copy/deploy.sh cloned 2>&1 | grep -q "last update of .* failed"'
check "but only once"                   sh -c '! sh copy/deploy.sh cloned 2>&1 | grep -q "last update of .* failed"'

git init -q plain
(cd plain && echo x > x && git add x && git commit -qm x && git checkout -q -b y)
check "other repositories are ignored"  absent plain/.agents

git init -q --template= old-clones/jaspOld
(cd old-clones/jaspOld && git pull -q ../../upstream master)
check "clone without hooks has only the module notes" absent old-clones/jaspOld/.agents
mkdir -p old-clones/jaspOld/.git/hooks
echo '#!/bin/sh' > old-clones/jaspOld/.git/hooks/post-merge
sh source/install.sh --no-template old-clones > /dev/null 2> message
check "install covers existing clones"  deployed old-clones/jaspOld
check "another hook is not overwritten" test "$(cat old-clones/jaspOld/.git/hooks/post-merge)" = '#!/bin/sh'
check "another hook is reported"        grep -q 'another hook is there' message
echo 'exit 0' >> old-clones/jaspOld/.git/hooks/post-checkout
hook=$(sed 's|/source/|/old source/|g' old-clones/jaspOld/.git/hooks/post-checkout) # as after an edit on Windows
printf '%s\n' "$hook" | awk '{ printf "%s\r\n", $0 }' > old-clones/jaspOld/.git/hooks/post-checkout
echo draft > old-clones/jaspOld/.git/hooks/post-checkout.new
mkdir -p old-clones/export/inst old-clones/export/.git
touch old-clones/export/inst/Description.qml
git init -q --template= old-clones
sh source/install.sh --no-template old-clones > /dev/null 2>&1
check "own line in our hook survives"   test "$(tail -n 1 old-clones/jaspOld/.git/hooks/post-checkout | tr -d '\r')" = 'exit 0'
check "our line is there once"          test "$(grep -c '# jasp-agent-instructions' old-clones/jaspOld/.git/hooks/post-checkout)" = 1
check "and points to this folder"       sh -c '! grep -q "old source" old-clones/jaspOld/.git/hooks/post-checkout'
rm old-clones/jaspOld/.agents/AGENTS.md
git -C old-clones/jaspOld checkout -q -b again 2>/dev/null
check "and still runs"                  deployed old-clones/jaspOld
check "a draft next to it survives"     grep -qx draft old-clones/jaspOld/.git/hooks/post-checkout.new
check "a folder that is no clone gets no hooks" absent old-clones/.git/hooks
check "nor does it get files"           absent old-clones/export/hooks
git -C old-clones/jaspOld config core.hooksPath .hooks
sh source/install.sh --no-template old-clones > /dev/null 2> message
check "core.hooksPath is left alone"    absent old-clones/jaspOld/.hooks
check "and reported"                    grep -q 'core.hooksPath is set to .hooks' message
git config --global core.hooksPath "$tmp/global-hooks"
sh source/install.sh > /dev/null 2> message
check "global core.hooksPath is reported" grep -q 'skipped new clones' message
git config --global --unset core.hooksPath

cp -R source "O'Brien source"
sh "O'Brien source/install.sh" >/dev/null
git clone -q upstream quoted 2>/dev/null
check "source path may contain quotes and spaces" deployed quoted
sh source/install.sh >/dev/null

touch "JASP app"
sed 's/\[ -t 0 \]/true/' source/install.sh > source/ask.sh
printf 'nowhere\n%s\n"JASP app"\n\n' "$(command -v sh)" | JASP_RSCRIPT= JASP_DESKTOP_EXE= sh source/ask.sh --no-template > /dev/null 2> message
check "install asks again for a missing program" grep -q 'There is no file nowhere' message
check "and writes the answers"          sh -c 'grep -q "^- Rscript: .*/sh" source/this-computer.md && grep -qxF -- "- JASP: \`JASP app\`" source/this-computer.md'
check "skipped questions are left out"  test "$(wc -l < source/this-computer.md)" -eq 2
sh source/ask.sh --no-template > /dev/null 2> message
check "install asks only once"          test ! -s message
rm source/ask.sh

mv source moved
git -C cloned checkout -q -b third 2> message
check "git works when the source is gone" test "$(git -C cloned branch --show-current)" = third
check "missing source is reported"      grep -q 'run its install.sh again' message

[ "$failed" = 0 ] && echo "all passed"
exit "$failed"
