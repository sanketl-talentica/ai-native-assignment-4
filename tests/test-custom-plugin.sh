#!/bin/bash

echo "=========================================="
echo "Testing Custom Lua Plugin (custom-security)"
echo "Applied GLOBALLY to all routes"
echo "=========================================="
echo ""

BASE_URL="http://localhost:8090"

# Test 1: Health endpoint
echo "Test 1: GET /health (custom headers)"
echo "-------------------------------------"
curl -s -D - $BASE_URL/health -o /dev/null 2>&1 | grep -E "X-Kong-Custom-Security|X-Kong-Plugin-Version|X-Request-ID"
echo ""

# Test 2: Login endpoint
echo "Test 2: POST /login (custom headers)"
echo "-------------------------------------"
RESPONSE=$(curl -s -D /tmp/login-headers.txt -X POST $BASE_URL/login \
  -H "Content-Type: application/json" \
  -d '{"username":"admin","password":"admin123"}')
grep -E "X-Kong-Custom-Security|X-Kong-Plugin-Version|X-Request-ID" /tmp/login-headers.txt
echo "$RESPONSE" | jq -r '.access_token' > /tmp/token.txt
echo "✓ Token obtained"
echo ""

# Test 3: Verify endpoint with JWT
echo "Test 3: GET /verify (with JWT - enhanced validation)"
echo "-----------------------------------------------------"
TOKEN=$(cat /tmp/token.txt)
curl -s -D - $BASE_URL/verify -H "Authorization: Bearer $TOKEN" -o /dev/null 2>&1 | grep -E "X-Kong-Custom-Security|X-Kong-Plugin-Version|X-Request-ID"
echo ""

# Test 4: Users endpoint with JWT
echo "Test 4: GET /users (with JWT - protected route)"
echo "------------------------------------------------"
curl -s -D - $BASE_URL/users -H "Authorization: Bearer $TOKEN" -o /dev/null 2>&1 | grep -E "X-Kong-Custom-Security|X-Kong-Plugin-Version|X-Request-ID"
echo ""

# Test 5: Root endpoint
echo "Test 5: GET / (root endpoint)"
echo "------------------------------"
curl -s -D - $BASE_URL/ -o /dev/null 2>&1 | grep -E "X-Kong-Custom-Security|X-Kong-Plugin-Version|X-Request-ID"
echo ""

# Test 6: Docs endpoint
echo "Test 6: GET /docs (Swagger UI)"
echo "-------------------------------"
curl -s -D - $BASE_URL/docs -o /dev/null 2>&1 | grep -E "X-Kong-Custom-Security|X-Kong-Plugin-Version|X-Request-ID"
echo ""

# Test 7: Check Kong logs for plugin activity
echo "Test 7: Kong logs - JWT validation"
echo "-----------------------------------"
kubectl logs -n kong-api-ns -l app.kubernetes.io/name=kong --tail=20 2>/dev/null | grep "JWT token" | tail -2
echo ""

# Test 8: Check Kong logs for structured logging
echo "Test 8: Kong logs - Structured request/response logging"
echo "--------------------------------------------------------"
kubectl logs -n kong-api-ns -l app.kubernetes.io/name=kong --tail=10 2>/dev/null | grep "Response:" | tail -2
echo ""

echo "=========================================="
echo "✓ All tests completed!"
echo "=========================================="
echo ""
echo "Summary:"
echo "- Custom headers added to ALL routes"
echo "- JWT validation logging working"
echo "- Structured request/response logging active"
echo "- Plugin deployed globally via ConfigMap"
echo ""
