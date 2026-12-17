#!/bin/sh
# Sets up automatic deployment of the agent files on this machine.
#
#   sh install.sh [--no-template] [folder ...]
#
# Adds the git hooks to the git template folder, which every new clone copies,
# and to the existing JASP modules in the given folders (a module, or a folder
# that contains modules). --no-template changes only those existing modules.

marker='# Added by jasp-agent-instructions'
src=$(cd "$(dirname "$0")" && pwd) || exit 1

template=1
[ "$1" = --no-template ] && { template=; shift; }

add_hooks() {
  mkdir -p "$1" || return
  for hook in post-checkout post-merge; do
    file=$1/$hook
    if [ -f "$file" ] && ! grep -q "^$marker" "$file"; then
      echo "skipped $file: another hook is there. Add this line to it: sh '$src/deploy.sh'" >&2
      continue
    fi
    cat > "$file" <<EOF
#!/bin/sh
$marker: deploys the agent files into JASP modules.
[ -f inst/Description.qml ] || exit 0
[ "\$3" = 0 ] && exit 0 # checkout of single files, not of a branch
if [ -f '$src/deploy.sh' ]; then
  sh '$src/deploy.sh'
else
  echo "jasp-agent-instructions: '$src' is gone, run install.sh again" >&2
fi
exit 0
EOF
    chmod +x "$file"
  done
}

if [ -n "$template" ]; then
  dir=$(git config --global --type=path init.templateDir)
  if [ -z "$dir" ]; then
    dir=$HOME/.git-templates
    git config --global init.templateDir "$dir"
  fi
  add_hooks "$dir/hooks"
  echo "new clones: hooks in $dir/hooks"
fi

for folder; do
  for module in "$folder" "$folder"/*/; do
    [ -f "$module/inst/Description.qml" ] || continue
    hooks=$(cd "$module" && git rev-parse --path-format=absolute --git-path hooks) || continue
    add_hooks "$hooks"
    echo "existing clone: $module"
    sh "$src/deploy.sh" "$module"
  done
done
