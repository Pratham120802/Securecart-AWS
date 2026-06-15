@echo off
REM ============================================================
REM SecureCart - Step 2: Deploy the custom VPC network foundation
REM ============================================================

set STACK_NAME=securecart-network
set REGION=us-east-1
set TEMPLATE=02-custom-vpc.yaml

echo Deploying stack: %STACK_NAME% to region %REGION% ...
echo.

aws cloudformation deploy ^
  --stack-name %STACK_NAME% ^
  --template-file %TEMPLATE% ^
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
