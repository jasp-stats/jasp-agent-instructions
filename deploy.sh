#!/bin/sh
# Copies the shared agent files into a checkout of a JASP module.
#
#   sh deploy.sh [--status] [module-folder]
#
# The git hooks written by install.sh call this after a clone, pull, branch
# switch or new worktree, so it always exits with 0: a problem here must not
# fail the git command. It needs only git and the tools that come with it.
#
# A module takes part when its .gitignore contains the block in
# module-files/gitignore. On a branch without that block, the files deployed
# earlier are removed again.

inspect=
if [ "$1" = --status ]; then inspect=1; shift; fi
say() { echo "jasp-agent-instructions: $*" >&2; }
fail() { say "nothing changed in $module: $*"; [ -z "$inspect" ] || exit 1; exit 0; }

src=$(cd "$(dirname "$0")" && pwd) || exit 0
[ -z "$inspect" ] || hook_src=$(printf '%s' "$src" | sed "s/'/'\\\\''/g")
if [ "$1" = --hook ]; then
  [ "$4" = 0 ] && exit 0 # checkout of single files, not of a branch
  set -- .
fi
unset $(git rev-parse --local-env-vars) # git sets these inside hooks

cd "${1:-.}" 2>/dev/null && top=$(git rev-parse --show-toplevel 2>/dev/null) && cd "$top" || { [ -z "$inspect" ] && exit 0; fail "expected a git checkout"; }
state=$(git rev-parse --absolute-git-dir)/jasp-agent-files # one per worktree
stage=$state/stage
manifest=$state/manifest # "<hash> <path>" of every file as it was deployed
module=$(basename "$top")

enabled=
[ -f inst/Description.qml ] && grep -q '^# JASP agent files:' .gitignore 2>/dev/null && enabled=1
if [ -n "$inspect" ]; then
  echo "Module: $module"
  echo "Instructions source: $(git -C "$src" rev-parse --short HEAD) (local index)"
  [ -f inst/Description.qml ] || fail "missing inst/Description.qml"
  [ -n "$enabled" ] || fail "module has not opted in"
  # Compare against a copy of the manifest. Never touch the real deployment state.
  state=$(mktemp -d) || exit 1
  trap 'rm -rf "${state:?}"' EXIT
  stage=$state/stage
  if [ -f "$manifest" ]; then cp "$manifest" "$state/manifest" || exit 1; fi
  manifest=$state/manifest
fi
[ -n "$enabled" ] || [ -f "$manifest" ] || exit 0
src=$(cd "$src" && git rev-parse --show-toplevel) || exit 0 # D:/... on Windows

# Write the files this module should have into $stage.
build_stage() {
  (cd "$src" && git ls-files AGENTS.md .agents .claude) > "$state/sources" || return 1
  (cd "$src" && git checkout-index --prefix="$stage/" --stdin) < "$state/sources" || return 1
  # The shared file moves down one directory. Keep Markdown links relative to it.
  [ -s "$stage/AGENTS.md" ] && mv "$stage/AGENTS.md" "$state/AGENTS.md" || return 1
  sed 's|](\.agents/|](|g' "$state/AGENTS.md" > "$stage/.agents/AGENTS.md" || return 1

  cat >> "$stage/.agents/AGENTS.md" <<END || return 1

## Agent Files

\`.agents/\` and \`.claude/\` are ignored copies. Edit shared files in \`$src\` (jasp-stats/jasp-agent-instructions). Commit lasting module-specific notes in the module's root \`AGENTS.md\` with the relevant code. Keep personal paths out.

## This Computer

END
  if [ -s "$src/this-computer.md" ]; then
    cat "$src/this-computer.md"
  else
    echo "The paths of R and JASP are not known yet. Use \`Rscript\` from the PATH. When it is missing or has the wrong version, or you need JASP, ask the user for the paths. Offer to write them to \`$src/this-computer.md\` (git-ignored, for all modules), one line each, such as \`- Rscript: <path>\`, \`- JASP: <path>\`, \`- JASP development build: <path>\`, and then run \`sh '$src/deploy.sh'\` here."
  fi >> "$stage/.agents/AGENTS.md" || return 1

  # Claude Code finds rules and skills only in .claude/. Its CLAUDE.md there
  # imports the module's AGENTS.md, which imports .agents/AGENTS.md.
  cp -R "$stage/.agents/rules" "$stage/.agents/skills" "$stage/.claude/"
}

# "<hash> <path>" for the paths listed in file $2, relative to folder $1.
hashes() {
  (cd "$1" && git hash-object --no-filters --stdin-paths) < "$2" > "$state/hashes" &&
    [ $(wc -l < "$state/hashes") -eq $(wc -l < "$2") ] && paste -d ' ' "$state/hashes" "$2"
}

# Is $1 a link, or inside a linked folder? What is there belongs to someone else.
linked() {
  part=$1
  until [ -L "$part" ]; do
    case $part in */*) part=${part%/*} ;; *) return 1 ;; esac
  done
}

# Fetch the newest instructions at most once a day. This runs in the background,
# so the next deployment uses them. Work on another branch is left alone.
update_source() {
  [ "$(cd "$src" && git rev-parse --abbrev-ref HEAD '@{upstream}' 2>/dev/null | tr '\n' ' ')" = 'main origin/main ' ] || return
  stamp=$(cd "$src" && git rev-parse --absolute-git-dir)/jasp-agent-update
  [ -f "$stamp.failed" ] && rm -f "$stamp.failed" && say "the last update of $src failed. Run git pull there."
  [ "$(cat "$stamp" 2>/dev/null)" = "$(date +%Y-%m-%d)" ] && return
  date +%Y-%m-%d > "$stamp"
  (
    cd "$src" && GIT_TERMINAL_PROMPT=0 git pull -q --ff-only || : > "$stamp.failed"
  ) </dev/null >/dev/null 2>&1 &
}

mkdir -p "$state" || exit 0
[ -d "$stage" ] && rm -rf "${stage:?}"
mkdir "$stage" && touch "$manifest" || fail "cannot write to $state"

# Collect everything first and change nothing if any of it fails.
: > "$state/wanted"
if [ -n "$enabled" ]; then
  build_stage || fail "could not prepare the files from $src"
  (cd "$stage" && find . -type f) > "$state/found" && sed 's|^\./||' "$state/found" > "$state/staged" || fail "could not list the files"
  git check-ignore --no-index --stdin < "$state/staged" > "$state/wanted" || fail "its .gitignore does not ignore the files"
fi
hashes "$stage" "$state/wanted" > "$state/new" || fail "could not read the new files"
cut -d ' ' -f 2- "$state/new" "$manifest" > "$state/unsorted" && sort -u "$state/unsorted" > "$state/paths" || fail "could not list the files"
while IFS= read -r path; do
  if linked "$path" || { [ -e "$path" ] && [ ! -f "$path" ]; }; then echo "other $path"
  elif [ -f "$path" ]; then echo "file $path"
  else echo "none $path"
  fi
done < "$state/paths" > "$state/seen"
[ $(wc -l < "$state/seen") -eq $(wc -l < "$state/paths") ] || fail "could not look at the present files"
sed -n 's/^file //p' "$state/seen" > "$state/present" && hashes "$top" "$state/present" > "$state/current" &&
  sed -n '/^other /p' "$state/seen" >> "$state/current" || fail "could not read the present files"
git ls-files > "$state/tracked" || fail "git ls-files failed"

# Decide per file: "<action> <hash afterwards> <hash before> <path>". Only a
# missing file, or one that is unchanged since it was deployed, is written or
# removed. Tracked files are left to git.
awk '
  FILENAME ~ /tracked$/  { tracked[$0] = 1; next }
  { path = substr($0, index($0, " ") + 1) }
  FILENAME ~ /manifest$/ { old[path] = $1; all[path] = 1; next }
  FILENAME ~ /current$/  { current[path] = $1; next }
                         { new[path] = $1; all[path] = 1 }
  END {
    for (path in all) {
      before = (path in old) ? old[path] : "-"
      now = (path in current) ? current[path] : "-"
      wanted = (path in new) ? new[path] : "-"
      if (path in tracked)                action = (wanted == "-") ? "" : "tracked -"
      else if (now == wanted)             action = (now == "-") ? "" : "same " now
      else if (now != "-" && now != before) action = "keep " before
      else if (wanted == "-")             action = "remove -"
      else                                action = "copy " wanted
      if (action != "") print action " " before " " path
    }
  }
' "$state/tracked" "$manifest" "$state/current" "$state/new" > "$state/actions" || fail "could not compare the files"

if [ -n "$inspect" ]; then
  for hook in post-checkout post-merge; do
    file=$(git rev-parse --git-path "hooks/$hook")
    status=missing
    if [ -f "$file" ]; then
      status="custom or different source"
      if grep -F "$hook_src/deploy.sh" "$file" | grep -qF '# jasp-agent-instructions'; then
        status=configured
        [ -x "$file" ] || status="not executable"
      fi
    fi
    echo "$hook: $status"
  done
  grep -qF '@.agents/AGENTS.md' AGENTS.md 2>/dev/null || echo "Missing shared import in AGENTS.md"
  awk '$1 == "keep" {print "Local edit or linked path:", $NF}
       $1 != "same" {count[$1]++}
       END {printf "Deployment: %d to copy, %d to remove, %d kept, %d tracked\n",
                   count["copy"], count["remove"], count["keep"], count["tracked"]}' "$state/actions"
  [ "$(wc -l < "$state/wanted")" -eq "$(wc -l < "$state/staged")" ] || echo "Some agent files are not ignored"
  for label in Rscript JASP "JASP development build"; do
    program=$(awk -F'\140' -v label="$label" '$1 == "- " label ": " {print $2; exit}' "$stage/.agents/AGENTS.md")
    if [ -z "$program" ] && [ "$label" = Rscript ]; then program=$(command -v Rscript); fi
    if [ -z "$program" ]; then echo "$label: not configured"
    elif [ -f "$program" ]; then echo "$label: $program"
    else echo "$label: missing ($program)"; fi
  done
  echo "qmllint: $(command -v qmllint || echo 'unavailable (optional)')"
  echo "R setup: not run by --status"
  exit 0
fi

copied=0 removed=0 kept= tracked= failed=
rm -f "$state/manifest.new"
while read -r action hash before path; do
  case $action in
    copy)
      if mkdir -p "$(dirname "$path")" && mv -f "$stage/$path" "$path"; then copied=$((copied + 1))
      else failed="$failed $path" hash=$before # the next run tries again
      fi ;;
    remove)
      if rm -f "$path"; then removed=$((removed + 1))
      else failed="$failed $path" hash=$before
      fi
      rmdir -p "$(dirname "$path")" 2>/dev/null ;;
    keep) kept="$kept $path" ;;
    tracked) tracked="$tracked $path" ;;
  esac
  [ "$hash" = - ] || echo "$hash $path" >> "$state/manifest.new" || { say "cannot write to $state"; exit 0; }
done < "$state/actions"
if [ -f "$state/manifest.new" ]; then mv "$state/manifest.new" "$manifest"; else rm -f "$manifest"; fi

[ "$copied" = 0 ] || say "deployed $copied file(s) to $module"
[ "$removed" = 0 ] || say "removed $removed file(s) from $module"
[ -z "$failed" ] || say "could not change:$failed"
[ -z "$kept" ] || say "kept locally changed:$kept. Move the changes to $src, then delete the copies."
[ -z "$tracked" ] || say "not deployed, because $module has committed them:$tracked"
if [ -n "$enabled" ]; then
  grep -qF '@.agents/AGENTS.md' AGENTS.md 2>/dev/null ||
    say "agents will not find the shared instructions, because AGENTS.md of $module does not name @.agents/AGENTS.md"
  [ $(wc -l < "$state/wanted") -eq $(wc -l < "$state/staged") ] ||
    say "not deployed, because $module does not ignore them: $(sort "$state/staged" "$state/wanted" | uniq -u | tr '\n' ' '). Update the block in its .gitignore."
  update_source
fi
exit 0
