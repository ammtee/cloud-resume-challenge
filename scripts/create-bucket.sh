#!/usr/bin/env bash
# Step 2: a private S3 bucket for the site. CloudFront reads it through OAC,
# so the bucket never needs to be public.
# shellcheck source=scripts/_common.sh
source "$(dirname "$0")/_common.sh"
: "${BUCKET:?set BUCKET}"

log "S3 bucket: $BUCKET"
if ! aws s3api head-bucket --bucket "$BUCKET" 2>/dev/null; then
  if [[ "$AWS_REGION" == "us-east-1" ]]; then
    aws s3api create-bucket --bucket "$BUCKET" >/dev/null
  else
    aws s3api create-bucket --bucket "$BUCKET" \
      --create-bucket-configuration "LocationConstraint=$AWS_REGION" >/dev/null
  fi
fi

aws s3api put-public-access-block --bucket "$BUCKET" --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

log "Bucket ready. Next: create the CloudFront distribution (docs/DEPLOY.md step 3)."
