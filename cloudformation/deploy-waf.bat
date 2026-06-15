@echo off
REM ============================================================
REM SecureCart - Step 5: Deploy AWS WAF for the ALB
REM ============================================================

set STACK_NAME=securecart-waf
set REGION=us-east-1
set TEMPLATE=05-waf.yaml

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
echo Deployment complete. Web ACL is associated with the ALB.
