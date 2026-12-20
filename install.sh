#!/bin/sh
# Sets up automatic deployment of the agent files on this machine.
#
#   sh install.sh [--no-template] [folder ...]
#
# Adds the git hooks to the git template folder, which every new clone copies,
# and to the existing JASP modules in the given folders (a module, or a folder
# that contains modules). --no-template changes only those existing modules.
#
# In a terminal it also asks where R and JASP are, for the agents, and writes
# the answers to this-computer.md. Delete that file to be asked again.

src=$(cd "$(dirname "$0")" && pwd) || exit 1
script=\'$(printf '%s' "$src/deploy.sh" | sed "s/'/'\\\\''/g")\' # quoted for sh
tag='# jasp-agent-instructions'
line="if [ -f $script ]; then sh $script --hook \"\$@\"; else echo 'jasp-agent-instructions is gone from this machine, run its install.sh again' >&2; fi $tag"

template=1
[ "$1" = --no-template ] && { template=; shift; }

# Write both hooks into folder $1. Only the line with our tag is ever replaced.
add_hooks() {
  mkdir -p "$1" || return 1
  for hook in post-checkout post-merge; do
    file=$1/$hook
    if [ ! -f "$file" ]; then
      echo '#!/bin/sh' > "$file" || return 1
    elif grep -q "$tag" "$file"; then # at its old place, an "exit" may follow
      new=$(while IFS= read -r text || [ -n "$text" ]; do
        case $text in *"$tag"*) text=$line ;; esac
        printf '%s\n' "$text"
      done < "$file") && printf '%s\n' "$new" > "$file" || return 1
      continue
    else
      echo "skipped $file: another hook is there. Add this line to it: $line" >&2
      continue
    fi
    printf '%s\n' "$line" >> "$file" && chmod +x "$file" || return 1
  done
}

# With core.hooksPath, git ignores the hooks that this script could write.
other_hooks() {
  echo "skipped $1: core.hooksPath is set to $2. Add this line to post-checkout and post-merge there: $line" >&2
}

if [ -n "$template" ]; then
  hookspath=$(git config --global core.hooksPath)
  dir=$(git config --global --path init.templateDir)
  if [ -n "$hookspath" ]; then
    other_hooks "new clones" "$hookspath"
  else
    if [ -z "$dir" ]; then
      dir=$HOME/.git-templates
      git config --global init.templateDir "$dir" || exit 1
    fi
    add_hooks "$dir/hooks" || { echo "could not write the hooks in $dir/hooks" >&2; exit 1; }
    echo "new clones: hooks in $dir/hooks"
  fi
fi

# The path as every program understands it: C:/... on Windows, not /c/... or C:\...
plain() { cygpath -m "$1" 2>/dev/null || printf '%s\n' "$1"; }
first() { for file; do [ -f "$file" ] && plain "$file" && return; done; }

# Ask for a program: label, its path if we can find it. No answer leaves it out.
ask() {
  while :; do
    printf '%s%s: ' "$1" "${2:+ [$2]}" >&2
    IFS= read -r answer || return
    answer=$(printf '%s' "${answer:-$2}" | tr -d '"')
    [ -n "$answer" ] || return
    answer=$(plain "$answer")
    [ -f "$answer" ] && break
    echo "There is no file $answer" >&2
  done
  printf -- '- %s: `%s`\n' "$1" "$answer"
}

if [ ! -f "$src/this-computer.md" ] && [ -t 0 ]; then
  echo "Where are these programs? Agents use them to run and test the modules. Enter accepts [the suggestion], or skips." >&2
  {
    ask "Rscript" "$(first "$JASP_RSCRIPT" "$(command -v Rscript)")"
    ask "JASP" "$(first "$JASP_DESKTOP_EXE" "/c/Program Files/JASP/JASPDesktop.exe" /Applications/JASP.app/Contents/MacOS/JASP)"
    ask "JASP development build" ""
  } > "$src/this-computer.md"
  [ -s "$src/this-computer.md" ] || rm "$src/this-computer.md"
elif [ ! -f "$src/this-computer.md" ]; then
  echo "To tell agents where R and JASP are, run install.sh in a terminal."
fi

for folder; do
  for module in "$folder" "$folder"/*/; do
    [ -f "$module/inst/Description.qml" ] || continue
    inside=$(cd "$module" && git rev-parse --show-prefix 2>/dev/null) && [ -z "$inside" ] || continue # no clone
    hookspath=$(cd "$module" && git config core.hooksPath)
    if [ -n "$hookspath" ]; then
      other_hooks "$module" "$hookspath"
    else
      gitdir=$(cd "$module" && git rev-parse --git-common-dir) && gitdir=$(cd "$module" && cd "$gitdir" && pwd) || continue
      add_hooks "$gitdir/hooks" || { echo "could not write the hooks in $gitdir/hooks" >&2; continue; }
      echo "existing clone: $module"
    fi
    sh "$src/deploy.sh" "$module"
  done
done
