#!/usr/bin/env bash
# Push new Lambda code. Used by GitHub Actions after the tests pass.
# shellcheck source=scripts/_common.sh
source "$(dirname "$0")/_common.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
(cd "$REPO_DIR/backend/visitor_counter" && zip -q "$TMP/function.zip" app.py)

log "Updating $FUNCTION"
aws lambda update-function-code --function-name "$FUNCTION" \
  --zip-file "fileb://$TMP/function.zip" --query LastModified --output text
aws lambda wait function-updated-v2 --function-name "$FUNCTION"
