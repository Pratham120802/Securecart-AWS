@echo off
REM ============================================================
REM SecureCart - Step 3: Deploy app into private tier (ALB + Bastion)
REM ============================================================

set STACK_NAME=securecart-app
set REGION=us-east-1
set TEMPLATE=03-app-private.yaml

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
