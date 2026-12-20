#!/bin/sh
# Switches a JASP module to the shared agent files, in two commits on its
# current branch: the first removes the agent files it has committed, the second
# ignores them and adds an AGENTS.md for notes on this module alone.
#
#   sh add-module.sh [module-folder]

stop() { echo "add-module.sh: $*" >&2; exit 1; }

files=$(cd "$(dirname "$0")/module-files" && pwd) || exit 1
cd "${1:-.}" && top=$(git rev-parse --show-toplevel) && cd "$top" || exit 1
[ -f inst/Description.qml ] || stop "$(pwd) is not a JASP module"
grep -q '^# JASP agent files:' .gitignore 2>/dev/null && stop "$(pwd) already has the block in its .gitignore"
[ -z "$(git status --porcelain)" ] || stop "commit or remove the local changes first"
case $(git symbolic-ref -q --short HEAD) in
  '' | main | master) stop "switch to a new branch first" ;;
esac

own=$(git ls-files AGENTS.md) && others=$(git -c core.quotePath=false ls-files -ci --exclude-from="$files/gitignore") || exit 1
if [ -z "$own" ] && { [ -e AGENTS.md ] || [ -L AGENTS.md ]; }; then
  stop "there is an AGENTS.md that git ignores. Move it away first, it would be committed"
fi

if [ -n "$own$others" ]; then
  (
    IFS='
'
    set -f # one argument per line, without wildcards
    git --literal-pathspecs rm -q -- $own $others
  ) || stop "could not remove the files"
  git commit -q -m "chore: remove agent files" || stop "could not commit"
fi

# Append file $1 to $2, which may not end with a newline.
append() {
  [ ! -s "$2" ] || [ -z "$(tail -c 1 "$2")" ] || echo >> "$2"
  cat "$1" >> "$2" && git -c core.safecrlf=false add -- "$2" || stop "could not change $2"
}
append "$files/gitignore" .gitignore
append "$files/Rbuildignore" .Rbuildignore
append "$files/AGENTS.md" AGENTS.md
git commit -q -m "chore: ignore agent files" || stop "could not commit"
# Write them again with the line endings that git uses here.
rm .gitignore .Rbuildignore AGENTS.md && git checkout -q HEAD -- .gitignore .Rbuildignore AGENTS.md

git log --oneline --stat -2
