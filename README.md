# SecureCart

A little AWS project I built to learn how to actually secure a web app properly
instead of just throwing it on a server and hoping for the best.

The idea is simple: start with a deliberately broken, insecure setup (a web app
+ database wide open to the internet), then fix it piece by piece until it's
something I'd be comfortable running for real. It's all CloudFormation so I can
tear it down and spin it back up whenever.

The app itself isn't the point - it's just a tiny PHP storefront that lists a
few products from a MySQL database. The real point is the networking and
security around it.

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

The way I think about it: WAF screens the traffic, the ALB is the only thing
facing the internet, and everything that matters (the app and the database)
hides in private subnets where nobody can poke at it directly. The bastion is
how I get in to admin the box, and the NAT lets the private stuff grab updates
without being exposed.

## How I built it (step by step)

I split it into 5 CloudFormation stacks so each piece could be deployed and
understood on its own:

1. **Baseline** (`01-vulnerable-baseline.yaml`) - the intentionally broken
   version. Public EC2, public RDS, security groups open to the whole internet,
   weak password, no encryption. This is the "before" picture.
2. **Custom VPC** (`02-custom-vpc.yaml`) - proper network foundation. Two public
   and two private subnets across two AZs, internet gateway, NAT gateway, route
   tables.
3. **Private migration** (`03-app-private.yaml`) - moved the EC2 and RDS into the
   private subnets, put an ALB out front, and added a bastion host for SSH.
4. **Data security** (`04-data-security.yaml`) - a locked-down S3 bucket and a
   least-privilege IAM role, plus RDS hardening (backups, encryption, IAM auth).
5. **WAF** (`05-waf.yaml`) - AWS WAF on the ALB with managed rules for SQLi, XSS,
   known bad inputs, and a rate limit.

Steps 2-5 are basically me undoing every bad decision from step 1.

## Running it yourself

You'll need the AWS CLI set up and a key pair. Everything defaults to
`us-east-1`. If you don't have a key pair yet:

```cmd
aws ec2 create-key-pair --key-name securecart-key --region us-east-1 ^
  --query "KeyMaterial" --output text > securecart-key.pem
```

Heads up - the `.pem` is gitignored, don't commit your private key.

Deploy order matters because the later stacks import values from the earlier
ones:

```cmd
cd cloudformation
deploy-vpc.bat
deploy-app.bat
```

Then the data + WAF stacks:

```cmd
aws cloudformation deploy --stack-name securecart-data ^
  --template-file 04-data-security.yaml --capabilities CAPABILITY_NAMED_IAM --region us-east-1
deploy-waf.bat
```

You have to pass your own `DBPassword` at deploy time - the templates ship with
a masked placeholder, no real credentials in here.

Once the app stack is up, grab the URL and open it in a browser:

```cmd
aws cloudformation describe-stacks --stack-name securecart-app ^
  --region us-east-1 --query "Stacks[0].Outputs" --output table
```

To SSH into the private web server, hop through the bastion:

```cmd
ssh -A -i securecart-key.pem ec2-user@<bastion-ip>
ssh ec2-user@<web-server-private-ip>
```

## Tearing it down

Delete in reverse order (the WAF and app stacks export/import values, so order
matters):

```cmd
aws cloudformation delete-stack --stack-name securecart-waf --region us-east-1
aws cloudformation delete-stack --stack-name securecart-app --region us-east-1
aws cloudformation delete-stack --stack-name securecart-data --region us-east-1
aws cloudformation delete-stack --stack-name securecart-network --region us-east-1
aws cloudformation delete-stack --stack-name securecart-baseline --region us-east-1
```

## A note on cost

This isn't free to leave running. The NAT gateway is the big one (~$32/mo),
then the ALB (~$16/mo), the RDS instances, and WAF (~$9/mo). I tear everything
down when I'm not actively using it. Don't forget the baseline stack if you
deployed it.

## Heads up

The baseline (step 1) is insecure on purpose. It's there to show what *not* to
do and to compare against. Don't leave it exposed any longer than you need to.
