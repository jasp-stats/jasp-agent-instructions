#!/bin/sh
# Copies the shared agent files into a checkout of a JASP module.
#
#   sh deploy.sh [module-folder]
#
# The git hooks written by install.sh call this after a clone, pull, branch
# switch or new worktree, so it always exits with 0: a problem here must not
# fail the git command. It needs only git and the tools that come with it.
#
# A module takes part when its .gitignore contains the block in
# module-files/gitignore. On a branch without that block, the files deployed
# earlier are removed again.

marker='# JASP agent files'
roots='AGENTS.md .claude .codex .agents .github'

say() { echo "jasp-agent-instructions: $*" >&2; }

src=$(cd "$(dirname "$0")" && pwd) || exit 0
unset $(git rev-parse --local-env-vars) # git sets these inside hooks
src=$(cd "$src" && git rev-parse --show-toplevel) || exit 0 # D:/... on Windows

cd "${1:-.}" 2>/dev/null && top=$(git rev-parse --show-toplevel 2>/dev/null) && cd "$top" || exit 0
[ -f inst/Description.qml ] && [ -f DESCRIPTION ] || exit 0

module=$(sed -n 's/^Package:[[:space:]]*\([A-Za-z0-9.]*\).*/\1/p' DESCRIPTION)
state=$(git rev-parse --absolute-git-dir)/jasp-agent-files # one per worktree
stage=$state/stage
manifest=$state/manifest # "<hash> <path>" of every file as it was deployed

# Write the files this module should have into $stage.
build_stage() {
  (cd "$src" && git ls-files AGENTS.md .claude .codex | git checkout-index --prefix="$stage/" --stdin) || return 1
  [ -f "$stage/AGENTS.md" ] || return 1

  if [ -f "$src/modules/$module/AGENTS.md" ]; then
    { echo; cat "$src/modules/$module/AGENTS.md"; } >> "$stage/AGENTS.md"
  fi
  cat >> "$stage/AGENTS.md" <<EOF

## Agent Files

\`AGENTS.md\`, \`.claude/\`, \`.codex/\`, \`.agents/\`, \`.github/instructions/\` and \`.github/skills/\` are git-ignored copies. Never edit or commit them here. Change the source in \`$src\` (jasp-stats/jasp-agent-instructions); text for this module only goes to \`modules/$module/AGENTS.md\` there.
EOF

  mkdir -p "$stage/.agents" "$stage/.github/instructions"
  cp -R "$stage/.claude/skills" "$stage/.agents/skills"
  cp -R "$stage/.claude/skills" "$stage/.github/skills"

  # Copilot: "paths:" list -> "applyTo:" string, and its own file name.
  awk -v dir="$stage/.github/instructions/" '
    function header() {
      print "---\napplyTo: \"" (globs == "" ? "**" : globs) "\"" > out
      if (description != "") print description > out
      print "---" > out
    }
    FNR == 1 {
      if (out != "") close(out)
      name = FILENAME; sub(/.*\//, "", name); sub(/(-instructions)?\.md$/, "", name)
      out = dir name ".instructions.md"
      globs = description = ""; front = /^---/
      if (front) next
      header()
    }
    front && /^---/          { front = 0; header(); next }
    front && /^description:/ { description = $0; next }
    front && /^ *- /         { gsub(/^ *- *"?|"? *$/, ""); globs = globs (globs == "" ? "" : ",") $0; next }
    front                    { next }
                             { print > out }
  ' "$stage"/.claude/rules/*.md
}

# Fetch the newest instructions at most once a day. This runs in the background,
# so the next deployment uses them.
update_source() {
  stamp=$(cd "$src" && git rev-parse --absolute-git-dir)/jasp-agent-update
  [ -n "$(find "$stamp" -mtime -1 2>/dev/null)" ] && return
  : > "$stamp"
  (cd "$src" && GIT_TERMINAL_PROMPT=0 git pull -q --ff-only) </dev/null >/dev/null 2>&1 &
}

# "<hash> <path>" for the paths on stdin, relative to folder $1.
hashes() {
  (cd "$1" && cat > "$state/paths" && git hash-object --no-filters --stdin-paths < "$state/paths" |
    awk -v paths="$state/paths" '{ getline path < paths; print $1, path }')
}

enabled=
grep -q "^$marker" .gitignore 2>/dev/null && enabled=1
[ -n "$enabled" ] || [ -f "$manifest" ] || exit 0

mkdir -p "$state" || exit 0
[ -d "$stage" ] && rm -rf "${stage:?}"
mkdir "$stage" || exit 0
touch "$manifest"
if [ -n "$enabled" ]; then
  build_stage || { say "could not prepare the files from $src"; exit 0; }
fi

(cd "$stage" && find . -type f) | sed 's|^\./||' | sort | hashes "$stage" > "$state/new"
cut -d' ' -f2- "$state/new" "$manifest" | sort -u | while IFS= read -r path; do
  [ -f "$path" ] && echo "$path"
done | hashes "$top" > "$state/current"
git ls-files $roots > "$state/tracked"

# Decide per file. Only a missing file, or one that is unchanged since it was
# deployed, is written or removed; tracked files are left to git.
awk '
  FILENAME ~ /tracked$/  { tracked[$0] = 1; next }
  { path = substr($0, index($0, " ") + 1) }
  FILENAME ~ /manifest$/ { old[path] = $1; all[path] = 1; next }
  FILENAME ~ /current$/  { current[path] = $1; next }
                         { new[path] = $1; all[path] = 1 }
  END {
    for (path in all) {
      if (path in tracked) continue
      changed = (path in current) && current[path] != old[path]
      if (!(path in new)) {
        if ((path in current) && !changed) print "remove - " path
      } else if (current[path] == new[path]) print "same " new[path] " " path
      else if (changed) print "keep " ((path in old) ? old[path] : "-") " " path
      else print "copy " new[path] " " path
    }
  }
' "$state/tracked" "$manifest" "$state/current" "$state/new" | sort > "$state/actions"

copied=0 removed=0 kept=
: > "$manifest"
while read -r action hash path; do
  case $action in
    copy)
      mkdir -p "$(dirname "$path")" && cp "$stage/$path" "$path" || continue
      copied=$((copied + 1)) ;;
    remove)
      rm -f "$path"
      rmdir -p "$(dirname "$path")" 2>/dev/null
      removed=$((removed + 1)) ;;
    keep)
      kept="$kept $path" ;;
  esac
  [ "$hash" = - ] || echo "$hash $path" >> "$manifest"
done < "$state/actions"

[ "$copied" = 0 ] || say "deployed $copied file(s) to $module"
[ "$removed" = 0 ] || say "removed $removed file(s) from $module, this branch does not use them"
[ -z "$kept" ] || say "kept locally changed:$kept. Move the changes to $src, then delete the copies."

[ -s "$manifest" ] || rm -f "$manifest"
[ -z "$enabled" ] || update_source
exit 0
