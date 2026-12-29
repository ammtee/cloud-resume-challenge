# Deploy notes

These are the steps I follow to build the stack from nothing. Parts of it are scripts and parts are console clicks, because a CloudFront distribution and an ACM certificate are much easier to understand the first time in the console.

Cost: inside the free tier this is close to zero. The only real cost is the domain (around 13 USD a year for a `.com` in Route 53) and 0.50 USD a month for the hosted zone.

## 0. Before you start

- An AWS account with MFA on the root user, and an IAM admin user for daily work.
- AWS CLI v2 set up (`aws configure`) and `zip` installed.
- `cp scripts/config.example.sh scripts/config.sh` and fill in the values.

## 1. Backend

```bash
bash scripts/create-backend.sh
curl -X POST <the URL it prints>
```

Running the `curl` a few times should give `{"visits": 1}`, then 2, then 3.

If the URL returns `403 Forbidden`, open the function in the console, go to Configuration, then Permissions, and check the resource-based policy. Newer accounts need `lambda:InvokeFunction` as well as `lambda:InvokeFunctionUrl` for a public URL. Deleting the URL and creating it again in the console with auth type NONE adds both.

## 2. Bucket

```bash
bash scripts/create-bucket.sh
```

The bucket stays private. Static website hosting stays off, because CloudFront reads the bucket directly.

## 3a. CloudFront without a custom domain (what I'm running now)

```bash
bash scripts/create-cdn.sh       # OAC + distribution + bucket policy, saves the IDs in config.sh
bash scripts/create-backend.sh   # run again so the counter's CORS only allows the CloudFront address
bash scripts/deploy-frontend.sh
```

Skip 3b and 4 below if you use this.

## 3b. Certificate, CloudFront and domain (console, when you have a domain)

1. Route 53: register a domain, or use one you already have. Route 53 creates the hosted zone.
2. ACM, region **us-east-1**: request a public certificate for `resume.<your-domain>`, choose DNS validation and click "Create records in Route 53". Wait until it says Issued.
3. CloudFront: create a distribution.
   - Origin: the S3 bucket (not the website endpoint). Origin access: Origin access control settings, create a new OAC.
   - Viewer protocol policy: Redirect HTTP to HTTPS.
   - Alternate domain name: `resume.<your-domain>`, with the certificate from step 2.
   - Default root object: `index.html`.
4. Copy the distribution ID into `DISTRIBUTION_ID` in `scripts/config.sh`.
5. Route 53: create an A record (Alias) for `resume.<your-domain>` pointing to the distribution.

## 4. Lock the bucket to CloudFront

```bash
bash scripts/apply-bucket-policy.sh
```

## 5. First deploy

```bash
bash scripts/deploy-frontend.sh
```

Open `https://resume.<your-domain>`. The counter in the footer should go up on every refresh.

## 6. GitHub Actions with OIDC

Quick way: `bash scripts/create-github-role.sh` creates the OIDC provider and the role, and prints the six variables to add in GitHub. The manual steps are below.

1. IAM, Identity providers: add an OpenID Connect provider with URL `https://token.actions.githubusercontent.com` and audience `sts.amazonaws.com`.
2. Create a role with a custom trust policy: paste `iam/github-actions-trust-policy.json` with your account ID in place of `__ACCOUNT_ID__`.
3. Add an inline policy from `iam/github-actions-deploy-policy.json`, with the placeholders filled in.
4. In the GitHub repo, go to Settings, Secrets and variables, Actions, Variables, and add `AWS_ROLE_ARN`, `AWS_REGION`, `BUCKET`, `TABLE`, `FUNCTION` and `DISTRIBUTION_ID`.
5. Push a small change to `main` and watch the Actions tab.

The deploy job skips itself until `AWS_ROLE_ARN` is set, so the tests still run before AWS is ready.

One thing that caught me: GitHub now puts the owner and repo IDs in the token's `sub` claim for newer repos, so the subject looks like `repo:ammtee@136895783/cloud-resume-challenge@1516921057:ref:refs/heads/main` instead of `repo:ammtee/cloud-resume-challenge:ref:refs/heads/main`. With only the old format in the trust policy, the deploy failed with "Not authorized to perform sts:AssumeRoleWithWebIdentity". I found the real subject in CloudTrail (the failed `AssumeRoleWithWebIdentity` event shows it in `principalId`) and the trust policy now accepts both formats.

## Clean up

```bash
bash scripts/teardown.sh
```

Then disable and delete the CloudFront distribution, delete the certificate and remove the Route 53 records in the console.
