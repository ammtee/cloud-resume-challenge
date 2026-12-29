#!/usr/bin/env bash
# Copy this to scripts/config.sh and fill it in. config.sh is in .gitignore.
export AWS_REGION="us-east-1"               # region for the bucket, table and Lambda
export BUCKET="resume-muzammil-CHANGE-ME"   # S3 bucket names are global, so make it unique
export TABLE="resume-visitor-count"
export FUNCTION="resume-visitor-counter"
export SITE_URL="https://resume.example.com" # your domain, used for CORS
export DISTRIBUTION_ID=""                    # fill in after you create CloudFront (step 3 in docs/DEPLOY.md)
