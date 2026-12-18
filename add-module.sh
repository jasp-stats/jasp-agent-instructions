#!/bin/sh
# Switches a JASP module to the shared agent files, in two commits on its
# current branch: the first removes the agent files it has committed, the second
# ignores them and adds an AGENTS.md for notes on this module alone.
#
#   sh add-module.sh [module-folder]

stop() { echo "add-module.sh: $*" >&2; exit 1; }

files=$(cd "$(dirname "$0")/module-files" && pwd) || exit 1
cd "${1:-.}" && cd "$(git rev-parse --show-toplevel)" || exit 1
[ -f inst/Description.qml ] || stop "$(pwd) is not a JASP module"
grep -q '^# JASP agent files:' .gitignore 2>/dev/null && stop "$(pwd) already has the block in its .gitignore"
[ -z "$(git status --porcelain)" ] || stop "commit or remove the local changes first"
case $(git symbolic-ref -q --short HEAD) in
  '' | main | master) stop "switch to a new branch first" ;;
esac

tracked() {
  git ls-files -ci --exclude-from="$files/gitignore"
  git ls-files AGENTS.md
}

if [ -n "$(tracked)" ]; then
  tracked | while IFS= read -r file; do git rm -q -- "$file" || exit 1; done || stop "could not remove the files"
  git commit -q -m "chore: remove agent files" || stop "could not commit"
fi

# Append file $1 to $2, which may not end with a newline.
append() {
  [ ! -s "$2" ] || [ -z "$(tail -c 1 "$2")" ] || echo >> "$2"
  cat "$1" >> "$2" && git add -- "$2" || stop "could not change $2"
}
append "$files/gitignore" .gitignore
append "$files/Rbuildignore" .Rbuildignore
append "$files/AGENTS.md" AGENTS.md
git commit -q -m "chore: ignore agent files" || stop "could not commit"

git log --oneline --stat -2
