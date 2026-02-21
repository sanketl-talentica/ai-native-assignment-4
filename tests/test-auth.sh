#!/bin/bash

# Test Authentication Flow
# Tests JWT authentication, login, token verification, and protected endpoints

KONG_URL="${KONG_URL:-http://localhost:8000}"
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "=========================================="
echo "Kong API Platform - Authentication Tests"
echo "=========================================="
echo ""
echo "Kong URL: $KONG_URL"
echo ""

# Test counter
PASSED=0
FAILED=0

# Function to print test result
print_result() {
    if [ $1 -eq 0 ]; then
        echo -e "${GREEN}✓ PASSED${NC}: $2"
        ((PASSED++))
    else
        echo -e "${RED}✗ FAILED${NC}: $2"
        ((FAILED++))
    fi
}

# Test 1: Health Check (Public Endpoint)
echo "Test 1: Health Check (Public Endpoint)"
RESPONSE=$(curl -s -w "\n%{http_code}" "$KONG_URL/health")
HTTP_CODE=$(echo "$RESPONSE" | tail -n1)
BODY=$(echo "$RESPONSE" | head -n-1)

if [ "$HTTP_CODE" = "200" ]; then
    print_result 0 "Health check endpoint accessible"
else
    print_result 1 "Health check failed (HTTP $HTTP_CODE)"
fi
echo ""

# Test 2: Login with Valid Credentials (Admin)
echo "Test 2: Login with Valid Credentials (Admin)"
RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "$KONG_URL/login" \
    -H "Content-Type: application/json" \
    -d '{"username":"admin","password":"admin123"}')
HTTP_CODE=$(echo "$RESPONSE" | tail -n1)
BODY=$(echo "$RESPONSE" | head -n-1)

if [ "$HTTP_CODE" = "200" ]; then
    JWT_TOKEN=$(echo "$BODY" | grep -o '"access_token":"[^"]*' | cut -d'"' -f4)
    if [ -n "$JWT_TOKEN" ]; then
        print_result 0 "Admin login successful, JWT token received"
        echo "   Token: ${JWT_TOKEN:0:50}..."
    else
        print_result 1 "Login response missing JWT token"
    fi
else
    print_result 1 "Admin login failed (HTTP $HTTP_CODE)"
fi
echo ""

# Test 3: Login with Invalid Credentials
echo "Test 3: Login with Invalid Credentials"
RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "$KONG_URL/login" \
    -H "Content-Type: application/json" \
    -d '{"username":"admin","password":"wrongpassword"}')
HTTP_CODE=$(echo "$RESPONSE" | tail -n1)

if [ "$HTTP_CODE" = "401" ]; then
    print_result 0 "Invalid credentials rejected correctly"
else
    print_result 1 "Invalid credentials should return 401 (got HTTP $HTTP_CODE)"
fi
echo ""

# Test 4: Verify Valid JWT Token
echo "Test 4: Verify Valid JWT Token"
if [ -n "$JWT_TOKEN" ]; then
    RESPONSE=$(curl -s -w "\n%{http_code}" "$KONG_URL/verify" \
        -H "Authorization: Bearer $JWT_TOKEN")
    HTTP_CODE=$(echo "$RESPONSE" | tail -n1)
    BODY=$(echo "$RESPONSE" | head -n-1)
    
    if [ "$HTTP_CODE" = "200" ]; then
        VALID=$(echo "$BODY" | grep -o '"valid":true')
        if [ -n "$VALID" ]; then
            print_result 0 "JWT token verification successful"
        else
            print_result 1 "JWT token marked as invalid"
        fi
    else
        print_result 1 "Token verification failed (HTTP $HTTP_CODE)"
    fi
else
    print_result 1 "No JWT token available for verification"
fi
echo ""

# Test 5: Verify Invalid JWT Token
echo "Test 5: Verify Invalid JWT Token"
RESPONSE=$(curl -s -w "\n%{http_code}" "$KONG_URL/verify" \
    -H "Authorization: Bearer invalid.token.here")
HTTP_CODE=$(echo "$RESPONSE" | tail -n1)
BODY=$(echo "$RESPONSE" | head -n-1)

if [ "$HTTP_CODE" = "200" ]; then
    VALID=$(echo "$BODY" | grep -o '"valid":false')
    if [ -n "$VALID" ]; then
        print_result 0 "Invalid token correctly identified"
    else
        print_result 1 "Invalid token should be marked as invalid"
    fi
else
    print_result 1 "Token verification endpoint failed (HTTP $HTTP_CODE)"
fi
echo ""

# Test 6: Access Protected Endpoint WITH JWT
echo "Test 6: Access Protected Endpoint WITH JWT"
if [ -n "$JWT_TOKEN" ]; then
    RESPONSE=$(curl -s -w "\n%{http_code}" "$KONG_URL/users" \
        -H "Authorization: Bearer $JWT_TOKEN")
    HTTP_CODE=$(echo "$RESPONSE" | tail -n1)
    BODY=$(echo "$RESPONSE" | head -n-1)
    
    if [ "$HTTP_CODE" = "200" ]; then
        USER_COUNT=$(echo "$BODY" | grep -o '"username"' | wc -l)
        if [ "$USER_COUNT" -ge 3 ]; then
            print_result 0 "Protected endpoint accessible with JWT ($USER_COUNT users returned)"
        else
            print_result 1 "Protected endpoint returned unexpected data"
        fi
    else
        print_result 1 "Protected endpoint failed with valid JWT (HTTP $HTTP_CODE)"
    fi
else
    print_result 1 "No JWT token available for protected endpoint test"
fi
echo ""

# Test 7: Access Protected Endpoint WITHOUT JWT
echo "Test 7: Access Protected Endpoint WITHOUT JWT"
RESPONSE=$(curl -s -w "\n%{http_code}" "$KONG_URL/users")
HTTP_CODE=$(echo "$RESPONSE" | tail -n1)

if [ "$HTTP_CODE" = "401" ]; then
    print_result 0 "Protected endpoint correctly rejects requests without JWT"
else
    print_result 1 "Protected endpoint should return 401 without JWT (got HTTP $HTTP_CODE)"
fi
echo ""

# Test 8: Login with User1 Credentials
echo "Test 8: Login with User1 Credentials"
RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "$KONG_URL/login" \
    -H "Content-Type: application/json" \
    -d '{"username":"user1","password":"password123"}')
HTTP_CODE=$(echo "$RESPONSE" | tail -n1)
BODY=$(echo "$RESPONSE" | head -n-1)

if [ "$HTTP_CODE" = "200" ]; then
    USER1_TOKEN=$(echo "$BODY" | grep -o '"access_token":"[^"]*' | cut -d'"' -f4)
    if [ -n "$USER1_TOKEN" ]; then
        print_result 0 "User1 login successful"
    else
        print_result 1 "User1 login response missing JWT token"
    fi
else
    print_result 1 "User1 login failed (HTTP $HTTP_CODE)"
fi
echo ""

# Test 9: Access Protected Endpoint with User1 Token
echo "Test 9: Access Protected Endpoint with User1 Token"
if [ -n "$USER1_TOKEN" ]; then
    RESPONSE=$(curl -s -w "\n%{http_code}" "$KONG_URL/users" \
        -H "Authorization: Bearer $USER1_TOKEN")
    HTTP_CODE=$(echo "$RESPONSE" | tail -n1)
    
    if [ "$HTTP_CODE" = "200" ]; then
        print_result 0 "User1 can access protected endpoint"
    else
        print_result 1 "User1 failed to access protected endpoint (HTTP $HTTP_CODE)"
    fi
else
    print_result 1 "No User1 token available for test"
fi
echo ""

# Summary
echo "=========================================="
echo "Test Summary"
echo "=========================================="
echo -e "Total Tests: $((PASSED + FAILED))"
echo -e "${GREEN}Passed: $PASSED${NC}"
echo -e "${RED}Failed: $FAILED${NC}"
echo ""

if [ $FAILED -eq 0 ]; then
    echo -e "${GREEN}All authentication tests passed!${NC}"
    exit 0
else
    echo -e "${RED}Some tests failed. Please check the output above.${NC}"
    exit 1
fi
