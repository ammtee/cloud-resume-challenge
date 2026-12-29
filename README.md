# Cloud Resume Challenge

My resume as a real website on AWS: **https://d1usoyd13ixp69.cloudfront.net**

The page sits in a private S3 bucket behind CloudFront with HTTPS. A small Lambda function counts visitors in DynamoDB, and GitHub Actions tests and deploys everything when I push to `main`. It runs on the free CloudFront address for now; the steps for adding a Route 53 domain are in the deploy notes.

I picked this project because it touches almost every AWS service I studied for the Cloud Practitioner exam, and you can't fake a site that's actually running.

## How it fits together

```
Visitor
  |  https://d1usoyd13ixp69.cloudfront.net   (Route 53 + ACM when I add a domain)
  v
CloudFront (HTTPS, caching, HTTP redirects to HTTPS)
                 |  Origin Access Control
                 v
             S3 bucket (private): index.html, styles.css, counter.js

Page loads ──> Lambda function URL ──> Lambda (Python 3.12) ──> DynamoDB
                                            "ADD visits 1", returns the new count

git push ──> GitHub Actions: pytest ──> deploy Lambda ──> sync S3 ──> clear CloudFront cache
```

## What's in the repo

| Path | What it is |
|---|---|
| `frontend/` | The resume page. Plain HTML, CSS and a few lines of JavaScript for the counter. |
| `backend/visitor_counter/app.py` | The Lambda function. One atomic `UpdateItem` call, so two visitors at the same moment can't overwrite each other. |
| `backend/tests/` | Pytest tests that run against a mocked DynamoDB table (moto), so they need no AWS account. |
| `iam/` | Every IAM policy in the project. Each one allows only the actions that identity needs, on one resource. |
| `scripts/` | Bash scripts I use to create, deploy and tear down the stack with the AWS CLI. |
| `.github/workflows/deploy.yml` | The pipeline. Tests run on every push, and deploys only from `main`. |
| `docs/DEPLOY.md` | Step by step build notes, including the console parts. |

## Security choices

I tried to keep every permission as small as I could:

- The S3 bucket blocks all public access. Only my CloudFront distribution can read it, through Origin Access Control and a bucket policy tied to that distribution's ARN.
- The Lambda role can call `dynamodb:UpdateItem` on one table and write its own logs. Nothing else.
- GitHub Actions doesn't use access keys. It signs in through OIDC, and the role trusts only the `main` branch of this repo. That role can upload to one bucket, clear one distribution's cache and update one function.
- The function URL only allows CORS from my domain, and the function never sends AWS error details back to the browser.

## Run the tests

```bash
pip install -r backend/requirements-dev.txt
pytest -q backend/tests
```

To preview the page, open `frontend/index.html` in a browser. The counter stays off locally because `config.js` is empty until a deploy fills it in.

## Status

Deployed in my AWS account (us-east-1) on 29 Dec 2026.

- [x] Resume page, Lambda counter, tests, IAM policies, scripts and pipeline written
- [x] Backend deployed (DynamoDB, Lambda, function URL with CORS locked to the site)
- [x] S3 + CloudFront with HTTPS live, bucket private behind Origin Access Control
- [x] GitHub Actions deploying on push through OIDC (no access keys)
- [ ] Custom domain in Route 53

## What I learned

Short notes as I hit things. See [docs/DEPLOY.md](docs/DEPLOY.md) for the full steps.

- The ACM certificate for CloudFront has to be in `us-east-1`, whatever region the rest of the stack is in.
- `ADD` in a DynamoDB update creates the attribute if it's missing, so I never had to seed the table.
- Pushing new files to S3 isn't enough. CloudFront keeps serving the old copy until the cache is invalidated.
