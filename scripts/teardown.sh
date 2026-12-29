#!/usr/bin/env bash
# Delete the backend and empty the bucket so nothing keeps billing.
# CloudFront, the certificate and the Route 53 records are removed in the console
# (a distribution has to be disabled before it can be deleted).
# shellcheck source=scripts/_common.sh
source "$(dirname "$0")/_common.sh"

read -r -p "Delete $FUNCTION, $TABLE and everything in s3://${BUCKET:-?}? Type yes: " ok
[[ "$ok" == "yes" ]] || { echo "Cancelled."; exit 1; }

aws lambda delete-function-url-config --function-name "$FUNCTION" 2>/dev/null || true
aws lambda delete-function --function-name "$FUNCTION" 2>/dev/null || true
aws iam delete-role-policy --role-name "${FUNCTION}-role" --policy-name counter-table-and-logs 2>/dev/null || true
aws iam delete-role --role-name "${FUNCTION}-role" 2>/dev/null || true
aws dynamodb delete-table --table-name "$TABLE" >/dev/null 2>&1 || true
if [[ -n "${BUCKET:-}" ]]; then
  aws s3 rm "s3://$BUCKET" --recursive || true
  aws s3api delete-bucket --bucket "$BUCKET" || true
fi
log "Backend removed. Disable and delete the CloudFront distribution in the console."
