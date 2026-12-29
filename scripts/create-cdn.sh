#!/usr/bin/env bash
# Step 3 (no custom domain): CloudFront in front of the private bucket, using
# Origin Access Control, HTTPS on the free *.cloudfront.net address.
# Saves DISTRIBUTION_ID and SITE_URL into scripts/config.sh, then locks the
# bucket so only this distribution can read it.
# shellcheck source=scripts/_common.sh
source "$(dirname "$0")/_common.sh"
: "${BUCKET:?set BUCKET}"

OAC_NAME="${BUCKET}-oac"
CACHING_OPTIMIZED="658327ea-f89d-4fab-a63d-7e88639e58f6"   # AWS managed cache policy
ORIGIN_DOMAIN="${BUCKET}.s3.${AWS_REGION}.amazonaws.com"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

log "Origin Access Control: $OAC_NAME"
OAC_ID="$(aws cloudfront list-origin-access-controls \
  --query "OriginAccessControlList.Items[?Name=='$OAC_NAME'].Id | [0]" --output text)"
if [[ -z "$OAC_ID" || "$OAC_ID" == "None" ]]; then
  OAC_ID="$(aws cloudfront create-origin-access-control --origin-access-control-config \
    "Name=$OAC_NAME,SigningProtocol=sigv4,SigningBehavior=always,OriginAccessControlOriginType=s3" \
    --query OriginAccessControl.Id --output text)"
fi

EXISTING="$(aws cloudfront list-distributions \
  --query "DistributionList.Items[?Origins.Items[0].DomainName=='$ORIGIN_DOMAIN'].Id | [0]" --output text 2>/dev/null || true)"

if [[ -n "$EXISTING" && "$EXISTING" != "None" ]]; then
  DISTRIBUTION_ID="$EXISTING"
  log "Distribution already exists: $DISTRIBUTION_ID"
else
  cat > "$TMP/dist.json" <<JSON
{
  "CallerReference": "$(date +%s)",
  "Comment": "Static site for $BUCKET",
  "Enabled": true,
  "DefaultRootObject": "index.html",
  "PriceClass": "PriceClass_100",
  "HttpVersion": "http2and3",
  "Origins": {
    "Quantity": 1,
    "Items": [{
      "Id": "s3-$BUCKET",
      "DomainName": "$ORIGIN_DOMAIN",
      "OriginAccessControlId": "$OAC_ID",
      "S3OriginConfig": { "OriginAccessIdentity": "" }
    }]
  },
  "DefaultCacheBehavior": {
    "TargetOriginId": "s3-$BUCKET",
    "ViewerProtocolPolicy": "redirect-to-https",
    "CachePolicyId": "$CACHING_OPTIMIZED",
    "Compress": true,
    "AllowedMethods": { "Quantity": 2, "Items": ["GET", "HEAD"] }
  },
  "CustomErrorResponses": {
    "Quantity": 1,
    "Items": [{ "ErrorCode": 403, "ResponsePagePath": "/index.html", "ResponseCode": "200", "ErrorCachingMinTTL": 60 }]
  }
}
JSON
  log "Creating CloudFront distribution (takes a few minutes to deploy everywhere)"
  DISTRIBUTION_ID="$(aws cloudfront create-distribution --distribution-config "file://$TMP/dist.json" \
    --query Distribution.Id --output text)"
fi

DOMAIN="$(aws cloudfront get-distribution --id "$DISTRIBUTION_ID" --query Distribution.DomainName --output text)"
export DISTRIBUTION_ID
SITE_URL="https://$DOMAIN"

CONFIG="$SCRIPT_DIR/config.sh"
if [[ -f "$CONFIG" ]]; then
  sed -i -e "s#^export DISTRIBUTION_ID=.*#export DISTRIBUTION_ID=\"$DISTRIBUTION_ID\"#" \
         -e "s#^export SITE_URL=.*#export SITE_URL=\"$SITE_URL\"#" "$CONFIG"
fi

log "Locking the bucket to this distribution"
render iam/bucket-policy.json > "$TMP/policy.json"
aws s3api put-bucket-policy --bucket "$BUCKET" --policy "file://$TMP/policy.json"

log "Done. Site: $SITE_URL  (distribution $DISTRIBUTION_ID)"
echo "Run create-backend.sh again so the counter's CORS allows $SITE_URL, then deploy-frontend.sh."
