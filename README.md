# SecureCart — AWS Secure Architecture (CloudFormation)

SecureCart is a hands-on AWS security project that takes a deliberately
**insecure** e-commerce baseline and hardens it, step by step, into a
production-style secure architecture using **Infrastructure as Code**
(AWS CloudFormation).

The app itself is a small PHP storefront backed by a MySQL database. The
focus of the project is the **architecture and security posture**, not the
application code.

## Architecture

```
                          ┌──────────────────────── VPC ────────────────────────┐
                          │   Public Subnets            Private Subnets          │
   User ──HTTPS/HTTP──►   │   ┌─────┐   ┌─────┐         ┌─────────┐  ┌────────┐  │
                          │   │ WAF │──►│ ALB │────────►│  EC2    │  │ Bastion│  │
   Internet Gateway ──►   │   └─────┘   └─────┘         │ (web)   │  └────────┘  │
                          │             ┌─────┐         └────┬────┘              │
                          │             │ NAT │              │                   │
                          │             └─────┘         ┌────▼────┐              │
                          │                             │  RDS    │              │
                          │                             │ (MySQL) │              │
                          │                             └─────────┘              │
                          └──────────────────────────────────────────────────────┘
```

- **WAF** filters web attacks before traffic reaches the load balancer.
- **ALB** (public) is the only internet-facing entry point to the app.
- **EC2** (private) runs the web app; reachable only via the ALB and Bastion.
- **RDS** (private) is the database; reachable only from the web server.
- **Bastion Host** provides secure SSH access into the private EC2.
- **NAT Gateway** gives the private tier outbound internet for updates.
- **S3** stores assets with public access blocked and TLS-only access.

## Build steps (each is a CloudFormation stack)

| Step | Stack | Template | What it does |
|------|-------|----------|--------------|
| 1 | `securecart-baseline` | `01-vulnerable-baseline.yaml` | Intentionally insecure baseline (public EC2 + public RDS) |
| 2 | `securecart-network` | `02-custom-vpc.yaml` | Custom VPC: public/private subnets, IGW, NAT, routing |
| 3 | `securecart-app` | `03-app-private.yaml` | Private EC2 + RDS, internet-facing ALB, Bastion Host |
| 4 | `securecart-data` | `04-data-security.yaml` | Secure S3 bucket + least-privilege IAM; RDS hardening |
| 5 | `securecart-waf` | `05-waf.yaml` | AWS WAF (Common, Known Bad Inputs, SQLi, rate limit) |

> Step 1 is a deliberately vulnerable "before" snapshot used to demonstrate
> the hardening in steps 2–5. It is **not** meant to be left running.

### Step 1 baseline — intentional vulnerabilities

The baseline is insecure **by design** so the later steps have something to
fix. It deliberately includes:

1. App and database both in **public subnets**.
2. EC2 security group open to the world — **SSH (22) and HTTP (80)** from `0.0.0.0/0`.
3. RDS security group open to the world — **MySQL (3306)** from `0.0.0.0/0`.
4. RDS **publicly accessible** from the internet.
5. **Weak/default credentials** (`admin` / masked placeholder).
6. **Hardcoded DB credentials** in the app source (`db.php`).
7. **No encryption** — unencrypted RDS storage, HTTP-only site (no TLS).
8. **No WAF, no Bastion, no NAT Gateway** — none of the protective controls.

## Prerequisites

- An AWS account and the AWS CLI configured (`aws configure`)
- Region: `us-east-1` (templates default to this)
- An EC2 key pair (the app stack defaults to one named `securecart-key`)

Create the key pair if you don't have one:

```cmd
aws ec2 create-key-pair --key-name securecart-key --region us-east-1 ^
  --query "KeyMaterial" --output text > securecart-key.pem
```

> `*.pem` files are gitignored — never commit your private key.

## Deploy

Deploy in order (later stacks import values from earlier ones):

```cmd
cd cloudformation
deploy-vpc.bat        REM step 2 - network foundation
deploy-app.bat        REM step 3 - app in private tier + ALB + Bastion
deploy-baseline.bat   REM step 1 - optional "before" snapshot
```

Then deploy the data-security (step 4) and WAF (step 5) stacks:

```cmd
aws cloudformation deploy --stack-name securecart-data ^
  --template-file 04-data-security.yaml --capabilities CAPABILITY_NAMED_IAM --region us-east-1
deploy-waf.bat
```

> You must supply a `DBPassword` parameter at deploy time — the templates ship
> with a masked placeholder default and no real credentials.

## Access

After the app stack deploys, get the live URL:

```cmd
aws cloudformation describe-stacks --stack-name securecart-app ^
  --region us-east-1 --query "Stacks[0].Outputs" --output table
```

Open the `WebsiteURL` (the ALB DNS name) in a browser.

SSH to the private web server via the Bastion:

```cmd
ssh -A -i securecart-key.pem ec2-user@<bastion-public-ip>
ssh ec2-user@<web-server-private-ip>
```

## Tear down

Delete in reverse order (WAF and app export/import values):

```cmd
aws cloudformation delete-stack --stack-name securecart-waf --region us-east-1
aws cloudformation delete-stack --stack-name securecart-app --region us-east-1
aws cloudformation delete-stack --stack-name securecart-data --region us-east-1
aws cloudformation delete-stack --stack-name securecart-network --region us-east-1
aws cloudformation delete-stack --stack-name securecart-baseline --region us-east-1
```

## Cost note

The main ongoing costs are the **NAT Gateway** (~$32/mo), **ALB** (~$16/mo),
**RDS** instances, and **WAF** (~$9/mo). Tear down the stacks when you're not
actively using them to avoid charges.

## Security highlights

- App and database isolated in **private subnets** (no public IPs)
- Least-privilege **security groups** (source = other SGs, not `0.0.0.0/0`)
- RDS **not publicly accessible**, **encrypted at rest**, automated backups,
  IAM authentication, CloudWatch log exports
- S3 with **all public access blocked**, default encryption, versioning, and
  an **HTTPS-only** bucket policy
- **WAF** protecting against XSS, SQL injection, known bad inputs, and floods
- SSH access only through a **Bastion Host**

---

*This project is for educational purposes. Step 1 is intentionally insecure;
do not expose it longer than needed.*
