#!/usr/bin/env bash
# Step 6: let GitHub Actions deploy without access keys.
# Creates the GitHub OIDC identity provider (once per account) and a role that
# only the main branch of this repo can assume, with the deploy policy attached.
# shellcheck source=scripts/_common.sh
source "$(dirname "$0")/_common.sh"
: "${BUCKET:?set BUCKET}" "${DISTRIBUTION_ID:?set DISTRIBUTION_ID}"

ROLE_NAME="${ROLE_NAME:-github-actions-cloud-resume}"
PROVIDER_ARN="arn:aws:iam::${ACCOUNT_ID}:oidc-provider/token.actions.githubusercontent.com"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

if ! aws iam get-open-id-connect-provider --open-id-connect-provider-arn "$PROVIDER_ARN" >/dev/null 2>&1; then
  log "Creating the GitHub OIDC provider"
  aws iam create-open-id-connect-provider \
    --url https://token.actions.githubusercontent.com \
    --client-id-list sts.amazonaws.com \
    --thumbprint-list 6938fd4d98bab03faadb97b34396831e3780aea1 1c58a3a8518e8759bf075b76b750d4f2df264fcd >/dev/null
fi

render iam/github-actions-trust-policy.json > "$TMP/trust.json"
render iam/github-actions-deploy-policy.json > "$TMP/deploy.json"

if ! aws iam get-role --role-name "$ROLE_NAME" >/dev/null 2>&1; then
  log "Creating role $ROLE_NAME"
  aws iam create-role --role-name "$ROLE_NAME" \
    --assume-role-policy-document "file://$TMP/trust.json" \
    --description "GitHub Actions deploy for ammtee/cloud-resume-challenge (main only)" >/dev/null
else
  aws iam update-assume-role-policy --role-name "$ROLE_NAME" --policy-document "file://$TMP/trust.json"
fi
aws iam put-role-policy --role-name "$ROLE_NAME" --policy-name deploy-site-and-counter \
  --policy-document "file://$TMP/deploy.json"

ROLE_ARN="$(aws iam get-role --role-name "$ROLE_NAME" --query Role.Arn --output text)"
log "Done. Add these as GitHub repository variables (Settings > Secrets and variables > Actions > Variables):"
cat <<VARS
AWS_ROLE_ARN=$ROLE_ARN
AWS_REGION=$AWS_REGION
BUCKET=$BUCKET
TABLE=$TABLE
FUNCTION=$FUNCTION
DISTRIBUTION_ID=$DISTRIBUTION_ID
VARS
