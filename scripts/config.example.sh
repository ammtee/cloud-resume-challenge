#!/usr/bin/env bash
# Copy this to scripts/config.sh and fill it in. config.sh is in .gitignore.
export AWS_REGION="us-east-1"               # region for the bucket, table and Lambda
export BUCKET="resume-muzammil-CHANGE-ME"   # S3 bucket names are global, so make it unique
export TABLE="resume-visitor-count"
export FUNCTION="resume-visitor-counter"
export SITE_URL=""                           # filled in by create-cdn.sh (or your own domain)
export DISTRIBUTION_ID=""                    # filled in by create-cdn.sh
