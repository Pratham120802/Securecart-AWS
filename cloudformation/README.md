# SecureCart — Step 1: Intentionally Vulnerable Baseline

This is the starting point of the SecureCart security-hardening exercise. It
deploys a working e-commerce demo (EC2 web app + RDS MySQL) that is
**deliberately insecure**. Later steps harden it toward the target
architecture (private subnets, WAF, NAT Gateway, Bastion Host, HTTPS).

> ⚠️ This stack is for a controlled learning environment only. It exposes a
> database and SSH to the public internet with weak credentials. Do not use
> in production and tear it down when you are done taking screenshots.

## What gets deployed

| Component | Detail |
|-----------|--------|
| VPC | `10.0.0.0/16` |
| Public Subnets | `10.0.1.0/24`, `10.0.2.0/24` (2 AZs) |
| Internet Gateway | Public route `0.0.0.0/0` |
| EC2 | Amazon Linux 2, Apache + PHP 7.4, SecureCart storefront |
| RDS | MySQL 8.0, `db.t3.micro`, DB name `securecart` |

## Intentional vulnerabilities (to be fixed in later steps)

1. **App and database in public subnets** — no private tier yet.
2. **EC2 security group open to the world** — SSH (22) and HTTP (80) from `0.0.0.0/0`.
3. **RDS security group open to the world** — MySQL (3306) from `0.0.0.0/0`.
4. **RDS is publicly accessible** — reachable directly from the internet.
5. **Weak/default credentials** — `admin` / `Password123!`.
6. **Hardcoded DB credentials in app source** — written to `db.php`.
7. **No encryption** — RDS storage unencrypted; site is HTTP-only (no TLS).
8. **No WAF, no Bastion, no NAT Gateway** — none of the protective controls yet.

## Deploy

```cmd
cd cloudformation
deploy-baseline.bat
```

Or directly:

```cmd
aws cloudformation deploy --stack-name securecart-baseline ^
  --template-file 01-vulnerable-baseline.yaml ^
  --capabilities CAPABILITY_NAMED_IAM --region us-east-1
```

RDS provisioning makes the first deploy take ~8-12 minutes.

## Get the live URL

```cmd
aws cloudformation describe-stacks --stack-name securecart-baseline ^
  --region us-east-1 --query "Stacks[0].Outputs" --output table
```

Open the `WebsiteURL` value in a browser to see the storefront and the
"Database: CONNECTED" status.

## Tear down (stop all costs)

```cmd
aws cloudformation delete-stack --stack-name securecart-baseline --region us-east-1
aws cloudformation wait stack-delete-complete --stack-name securecart-baseline --region us-east-1
```

## Notes / gotchas

- **PHP version:** Amazon Linux 2's default `php` package is 5.4, whose mysqlnd
  driver cannot authenticate against MySQL 8.0's default
  `caching_sha2_password` plugin. The user-data installs **PHP 7.4** via
  `amazon-linux-extras` to fix this.
- No SSH key pair is attached (SSH is open in the SG but not usable). Later
  steps introduce a Bastion Host for secure access.
