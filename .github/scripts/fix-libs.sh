#!/usr/bin/env bash
# Adds the libraries a new Waterfox needs to the package.
# Usage: fix-libs.sh [nix-file]
# Writes a report in $REPORT (default: libs.md) for the pull request.
set -euo pipefail

file=${1:-packages/waterfox/unwrapped.nix}
map="$(dirname "$0")/libs.txt"
report=${REPORT:-libs.md}
log=$(mktemp)
added=$(mktemp)
unknown=$(mktemp)
status=broken
trap 'write_report; rm -f "$log" "$added" "$unknown"' EXIT

# The package that provides a soname. Prints nothing when there is no entry.
package_for() {
  awk -v soname="$1" '$1 == soname { print $2; exit }' "$map"
}

# Name in the function arguments: "xorg.libX11" -> "xorg".
arg_for() {
  printf '%s\n' "${1%%.*}"
}

# Adds one package to the arguments and to buildInputs.
add_package() {
  local pkg=$1 top tmp need_arg=1
  top=$(arg_for "$pkg")
  if grep -qx "  $top," "$file"; then
    need_arg=0
  fi
  tmp=$(mktemp)
  awk -v pkg="$pkg" -v top="$top" -v need_arg="$need_arg" '
    need_arg == 1 && !done && /^\{$/ { print; print "  " top ","; done = 1; next }
    /^  buildInputs = \[$/ { in_inputs = 1; print; next }
    in_inputs && /^  \];$/ { print "    " pkg; in_inputs = 0; print; next }
    { print }
  ' "$file" > "$tmp"
  mv "$tmp" "$file"
}

write_report() {
  {
    echo "### Libraries"
    echo
    if [ -s "$added" ] || [ -s "$unknown" ]; then
      if [ -s "$added" ]; then
        echo "New libraries, added to \`buildInputs\`:"
        echo
        awk '{ print "- `" $1 "` -> `" $3 "`" }' "$added"
        echo
      fi
      if [ -s "$unknown" ]; then
        echo "New libraries with no package in the map, please add them by hand:"
        echo
        sed 's/^/- `/; s/$/`/' "$unknown"
        echo
      fi
    else
      echo "The needed libraries are the same as in the old release."
      echo
    fi

    if [ "$status" = broken ]; then
      echo "The build **failed**. Last lines of the log:"
      echo
      echo '```'
      tail -n 25 "$log"
      echo '```'
    else
      echo "The build passed."
    fi
  } > "$report"
}

# Try the build, add what is missing, try again.
for _ in 1 2 3; do
  if nix build .#waterfox-unwrapped --no-link -L > "$log" 2>&1; then
    status=ok
    break
  fi

  # autoPatchelfHook names the libraries it cannot find.
  failed=$(sed -n 's/.*auto-patchelf could not satisfy dependency \([^ ]*\) wanted by.*/\1/p' "$log" | sort -u)
  if [ -z "$failed" ]; then
    break
  fi

  progress=0
  for soname in $failed; do
    pkg=$(package_for "$soname")
    if [ -z "$pkg" ]; then
      echo "$soname" >> "$unknown"
      continue
    fi
    add_package "$pkg"
    echo "$soname -> $pkg" >> "$added"
    progress=1
  done
  if [ "$progress" = 0 ]; then
    break
  fi
done

sort -u -o "$added" "$added"
sort -u -o "$unknown" "$unknown"

if [ "$status" = ok ]; then
  exit 0
fi
exit 1
