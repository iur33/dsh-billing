#!/bin/sh
# Link dsh-billing into a DSH profile and add its loader row.
# Idempotent: safe to re-run after an app update or a plugin edit.
#
#   ./scripts/install.sh
#   PEAK_BILLING_SSH_HOST=my-server PEAK_BILLING_SSH_LABEL=My-Server ./scripts/install.sh
set -eu

PLUGIN_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
DSH_HOME=${DSH_HOME:-"$HOME/.dsh"}
PROFILE=${DSH_PROFILE:-desktop}
PROFILE_DIR="$DSH_HOME/profiles/$PROFILE"
PATCH="$PROFILE_DIR/cordis.patch.yml"
SSH_HOST=${PEAK_BILLING_SSH_HOST:-}
SSH_LABEL=${PEAK_BILLING_SSH_LABEL:-$SSH_HOST}

if [ ! -d "$PROFILE_DIR" ]; then
  echo "no such profile: $PROFILE_DIR" >&2
  echo "pass DSH_PROFILE=<name> (the desktop app uses 'desktop')" >&2
  exit 1
fi

LINK="$PROFILE_DIR/node_modules/dsh-billing"
if [ -e "$LINK" ] && [ ! -L "$LINK" ]; then
  echo "refusing to replace existing installation: $LINK" >&2
  exit 1
fi
if [ -L "$PATCH" ] || { [ -e "$PATCH" ] && [ ! -f "$PATCH" ]; }; then
  echo "expected a regular patch file: $PATCH" >&2
  exit 1
fi
umask 077
mkdir -p "$PROFILE_DIR/node_modules"
tmp=$(mktemp "$PROFILE_DIR/.billing.XXXXXXXX")
trap 'rm -f "$tmp"' EXIT
if [ -f "$PATCH" ] && grep -Eq "^[[:space:]]*- id: ['\"]?billing['\"]?[[:space:]]*(#.*)?$" "$PATCH"; then
  ln -sfn "$PLUGIN_DIR" "$LINK"
  echo "patch row already present in $PATCH (left untouched)"
else
  if [ -f "$PATCH" ]; then
    backup=$(mktemp "$PATCH.bak-XXXXXXXX")
    cp "$PATCH" "$backup" || { echo "backup failed: $PATCH" >&2; exit 1; }
    # Only remove a document-level empty list, preserving comments and nested values.
    sed -E 's/^\[\][[:space:]]*(#.*)?$/\1/' "$PATCH" > "$tmp"
  fi
  {
    printf '\n- insert:\n    - id: billing\n      name: '"'"'dsh-billing'"'"'\n'
    if [ -n "$SSH_HOST" ]; then
      printf '      config:\n        fleet:\n          sshHost: %s\n' "$SSH_HOST"
      [ "$SSH_LABEL" = "$SSH_HOST" ] || printf '          label: %s\n' "$SSH_LABEL"
    fi
  } >> "$tmp"
  ln -sfn "$PLUGIN_DIR" "$LINK"
  mv "$tmp" "$PATCH"
  echo "added billing row to $PATCH"
fi

echo "linked $PLUGIN_DIR -> $PROFILE_DIR/node_modules/dsh-billing"
echo "restart the app (or 'dsh --profile $PROFILE') to load it"
