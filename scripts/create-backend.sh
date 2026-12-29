#!/usr/bin/env bash
# Step 1: DynamoDB table, Lambda role, Lambda function and a public function URL.
# Safe to run again: it skips anything that already exists.
# shellcheck source=scripts/_common.sh
source "$(dirname "$0")/_common.sh"

ROLE_NAME="${FUNCTION}-role"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

log "DynamoDB table: $TABLE"
if ! aws dynamodb describe-table --table-name "$TABLE" >/dev/null 2>&1; then
  aws dynamodb create-table \
    --table-name "$TABLE" \
    --attribute-definitions AttributeName=id,AttributeType=S \
    --key-schema AttributeName=id,KeyType=HASH \
    --billing-mode PAY_PER_REQUEST >/dev/null
  aws dynamodb wait table-exists --table-name "$TABLE"
fi

log "IAM role: $ROLE_NAME"
if ! aws iam get-role --role-name "$ROLE_NAME" >/dev/null 2>&1; then
  aws iam create-role --role-name "$ROLE_NAME" \
    --assume-role-policy-document "file://$REPO_DIR/iam/lambda-trust-policy.json" >/dev/null
  # new roles take a few seconds before Lambda can use them
  sleep 10
fi
render iam/lambda-execution-policy.json > "$TMP/exec.json"
aws iam put-role-policy --role-name "$ROLE_NAME" \
  --policy-name counter-table-and-logs \
  --policy-document "file://$TMP/exec.json"
ROLE_ARN="$(aws iam get-role --role-name "$ROLE_NAME" --query Role.Arn --output text)"

log "Packaging Lambda code"
(cd "$REPO_DIR/backend/visitor_counter" && zip -q "$TMP/function.zip" app.py)

log "Lambda function: $FUNCTION"
if ! aws lambda get-function --function-name "$FUNCTION" >/dev/null 2>&1; then
  aws lambda create-function \
    --function-name "$FUNCTION" \
    --runtime python3.12 \
    --handler app.lambda_handler \
    --role "$ROLE_ARN" \
    --zip-file "fileb://$TMP/function.zip" \
    --timeout 5 --memory-size 128 \
    --environment "Variables={TABLE_NAME=$TABLE}" >/dev/null
  aws lambda wait function-active-v2 --function-name "$FUNCTION"
else
  aws lambda update-function-code --function-name "$FUNCTION" \
    --zip-file "fileb://$TMP/function.zip" >/dev/null
fi

# Before CloudFront exists SITE_URL can be empty: allow any origin until it is known
ORIGIN="${SITE_URL:-*}"
log "Function URL with CORS for $ORIGIN"
CORS="AllowOrigins=$ORIGIN,AllowMethods=GET,POST,MaxAge=300"
if ! aws lambda get-function-url-config --function-name "$FUNCTION" >/dev/null 2>&1; then
  aws lambda create-function-url-config --function-name "$FUNCTION" \
    --auth-type NONE --cors "$CORS" >/dev/null
  aws lambda add-permission --function-name "$FUNCTION" \
    --statement-id public-url --action lambda:InvokeFunctionUrl \
    --principal '*' --function-url-auth-type NONE >/dev/null
  # Newer accounts also need lambda:InvokeFunction for a public URL, limited to calls
  # that come through the function URL. Older CLI versions don't know the flag, so skip quietly.
  aws lambda add-permission --function-name "$FUNCTION" \
    --statement-id public-url-invoke --action lambda:InvokeFunction \
    --principal '*' --invoked-via-function-url >/dev/null 2>&1 || true
else
  aws lambda update-function-url-config --function-name "$FUNCTION" --cors "$CORS" >/dev/null
fi

URL="$(aws lambda get-function-url-config --function-name "$FUNCTION" --query FunctionUrl --output text)"
log "Done. Counter URL: $URL"
echo "Test it: curl -X POST $URL"
