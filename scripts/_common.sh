#!/usr/bin/env bash
# Shared helpers. Loads config and fills the placeholders in the IAM templates.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"

if [[ -f "$SCRIPT_DIR/config.sh" ]]; then
  # shellcheck source=/dev/null
  source "$SCRIPT_DIR/config.sh"
fi

: "${AWS_REGION:?set AWS_REGION in scripts/config.sh}"
: "${TABLE:?set TABLE}" "${FUNCTION:?set FUNCTION}"
export AWS_DEFAULT_REGION="$AWS_REGION"

ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
export ACCOUNT_ID

render() {
  # render iam/some-policy.json -> prints it with real values
  sed -e "s/__ACCOUNT_ID__/${ACCOUNT_ID}/g" \
      -e "s/__REGION__/${AWS_REGION}/g" \
      -e "s/__TABLE__/${TABLE}/g" \
      -e "s/__FUNCTION__/${FUNCTION}/g" \
      -e "s/__BUCKET__/${BUCKET:-}/g" \
      -e "s/__DISTRIBUTION_ID__/${DISTRIBUTION_ID:-}/g" \
      "$REPO_DIR/$1"
}

log() { echo "==> $*"; }
