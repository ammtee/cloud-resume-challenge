#!/usr/bin/env bash
# Upload the site and clear the CloudFront cache.
# Runs on my laptop or inside GitHub Actions.
# shellcheck source=scripts/_common.sh
source "$(dirname "$0")/_common.sh"
: "${BUCKET:?set BUCKET}" "${DISTRIBUTION_ID:?set DISTRIBUTION_ID}"

BUILD="$(mktemp -d)"
trap 'rm -rf "$BUILD"' EXIT
cp -R "$REPO_DIR/frontend/." "$BUILD/"

URL="$(aws lambda get-function-url-config --function-name "$FUNCTION" --query FunctionUrl --output text)"
log "Pointing the page at $URL"
printf 'window.COUNTER_API_URL = "%s";\n' "$URL" > "$BUILD/config.js"

log "Syncing to s3://$BUCKET"
aws s3 sync "$BUILD/" "s3://$BUCKET/" --delete --cache-control "max-age=300"

log "Invalidating CloudFront cache"
aws cloudfront create-invalidation --distribution-id "$DISTRIBUTION_ID" \
  --paths "/*" --query Invalidation.Id --output text
