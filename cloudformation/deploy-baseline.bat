@echo off
REM ============================================================
REM SecureCart - Step 1: Deploy the intentionally VULNERABLE baseline
REM ============================================================

set STACK_NAME=securecart-baseline
set REGION=us-east-1
set TEMPLATE=01-vulnerable-baseline.yaml

echo Deploying stack: %STACK_NAME% to region %REGION% ...
echo.

aws cloudformation deploy ^
  --stack-name %STACK_NAME% ^
  --template-file %TEMPLATE% ^
  --capabilities CAPABILITY_NAMED_IAM ^
  --region %REGION%

if %ERRORLEVEL% NEQ 0 (
  echo.
  echo Deployment FAILED. Check the error above.
  exit /b %ERRORLEVEL%
)

echo.
echo Deployment complete. Stack outputs:
aws cloudformation describe-stacks ^
  --stack-name %STACK_NAME% ^
  --region %REGION% ^
  --query "Stacks[0].Outputs" ^
  --output table
