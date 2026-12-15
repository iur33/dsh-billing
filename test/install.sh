#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
export DSH_HOME="$root" DSH_PROFILE=desktop
unset PEAK_BILLING_SSH_HOST PEAK_BILLING_SSH_LABEL
profile="$root/profiles/desktop"
patch="$profile/cordis.patch.yml"
mkdir -p "$profile"
for kind in missing empty list comment installed unrelated; do
  rm -f "$patch" "$profile/node_modules/dsh-billing"
  case "$kind" in
    empty) : > "$patch" ;;
    list) echo '[]' > "$patch" ;;
    comment) printf '# config\n[] # empty\n' > "$patch" ;;
    installed) printf "%s\n" "- insert:" "    - id: 'billing'" > "$patch" ;;
    unrelated) printf "%s\n" "- insert:" "    - id: billing-other" > "$patch" ;;
  esac
  sh scripts/install.sh >/dev/null
  test "$(readlink "$profile/node_modules/dsh-billing")" = "$PWD"
  test "$(grep -Ec "id: '?billing'?$" "$patch")" = 1
  if grep -Fq '[]' "$patch"; then exit 1; fi
  cp "$patch" "$root/original"
  sh scripts/install.sh >/dev/null
  cmp "$patch" "$root/original"
done
echo 'ok — installation and repeated setup'
