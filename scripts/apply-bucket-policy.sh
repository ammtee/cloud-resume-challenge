#!/usr/bin/env bash
# Step 4: after CloudFront exists, let only that distribution read the bucket.
# shellcheck source=scripts/_common.sh
source "$(dirname "$0")/_common.sh"
: "${BUCKET:?set BUCKET}" "${DISTRIBUTION_ID:?set DISTRIBUTION_ID in config.sh first}"

TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT
render iam/bucket-policy.json > "$TMP"
aws s3api put-bucket-policy --bucket "$BUCKET" --policy "file://$TMP"
log "Bucket policy applied for distribution $DISTRIBUTION_ID"
