#!/bin/bash

# Test Custom Kong Lua Plugin Headers
# Tests custom-security plugin header injection and functionality

KONG_URL="${KONG_URL:-http://localhost:8000}"
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "=========================================="
echo "Kong API Platform - Custom Headers Tests"
echo "=========================================="
echo ""
echo "Kong URL: $KONG_URL"
echo "Testing custom-security Lua plugin"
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

# Test 1: Verify Custom Security Header Present
echo "Test 1: Verify Custom Security Header Present"
RESPONSE=$(curl -s -i "$KONG_URL/health" 2>&1)
CUSTOM_HEADER=$(echo "$RESPONSE" | grep -i "X-Kong-Custom-Security" || true)

if [ -n "$CUSTOM_HEADER" ]; then
    print_result 0 "X-Kong-Custom-Security header present"
    echo "   $CUSTOM_HEADER"
else
    print_result 1 "X-Kong-Custom-Security header not found"
fi
echo ""

# Test 2: Verify Plugin Version Header
echo "Test 2: Verify Plugin Version Header"
RESPONSE=$(curl -s -i "$KONG_URL/health" 2>&1)
VERSION_HEADER=$(echo "$RESPONSE" | grep -i "X-Kong-Plugin-Version" || true)

if [ -n "$VERSION_HEADER" ]; then
    print_result 0 "X-Kong-Plugin-Version header present"
    echo "   $VERSION_HEADER"
else
    print_result 1 "X-Kong-Plugin-Version header not found"
fi
echo ""

# Test 3: Verify Request ID Header (UUID)
echo "Test 3: Verify Request ID Header (UUID)"
RESPONSE=$(curl -s -i "$KONG_URL/health" 2>&1)
REQUEST_ID=$(echo "$RESPONSE" | grep -i "X-Request-ID:" | awk '{print $2}' | tr -d '\r')

if [ -n "$REQUEST_ID" ]; then
    # Check if it's a valid UUID format
    if [[ $REQUEST_ID =~ ^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$ ]]; then
        print_result 0 "X-Request-ID header present with valid UUID format"
        echo "   Request ID: $REQUEST_ID"
    else
        print_result 1 "X-Request-ID present but not valid UUID format: $REQUEST_ID"
    fi
else
    print_result 1 "X-Request-ID header not found"
fi
echo ""

# Test 4: Verify Unique Request IDs
echo "Test 4: Verify Unique Request IDs for Multiple Requests"
REQUEST_ID_1=$(curl -s -i "$KONG_URL/health" 2>&1 | grep -i "X-Request-ID:" | awk '{print $2}' | tr -d '\r')
sleep 1
REQUEST_ID_2=$(curl -s -i "$KONG_URL/health" 2>&1 | grep -i "X-Request-ID:" | awk '{print $2}' | tr -d '\r')

if [ "$REQUEST_ID_1" != "$REQUEST_ID_2" ]; then
    print_result 0 "Request IDs are unique for different requests"
    echo "   Request 1: $REQUEST_ID_1"
    echo "   Request 2: $REQUEST_ID_2"
else
    print_result 1 "Request IDs should be unique (both are $REQUEST_ID_1)"
fi
echo ""

# Test 5: Custom Headers on Protected Endpoint
echo "Test 5: Custom Headers on Protected Endpoint (/users)"
# First get a JWT token
TOKEN_RESPONSE=$(curl -s -X POST "$KONG_URL/login" \
    -H "Content-Type: application/json" \
    -d '{"username":"admin","password":"admin123"}')
JWT_TOKEN=$(echo "$TOKEN_RESPONSE" | grep -o '"access_token":"[^"]*' | cut -d'"' -f4)

if [ -n "$JWT_TOKEN" ]; then
    RESPONSE=$(curl -s -i "$KONG_URL/users" \
        -H "Authorization: Bearer $JWT_TOKEN" 2>&1)
    
    CUSTOM_HEADER=$(echo "$RESPONSE" | grep -i "X-Kong-Custom-Security" || true)
    REQUEST_ID=$(echo "$RESPONSE" | grep -i "X-Request-ID" || true)
    
    if [ -n "$CUSTOM_HEADER" ] && [ -n "$REQUEST_ID" ]; then
        print_result 0 "Custom headers present on protected endpoint"
    else
        print_result 1 "Custom headers missing on protected endpoint"
    fi
else
    print_result 1 "Could not obtain JWT token for test"
fi
echo ""

# Test 6: Custom Headers on Public Endpoints
echo "Test 6: Custom Headers on All Public Endpoints"
ENDPOINTS=("/health" "/verify")
ALL_PRESENT=true

for endpoint in "${ENDPOINTS[@]}"; do
    RESPONSE=$(curl -s -i "$KONG_URL$endpoint" 2>&1)
    CUSTOM_HEADER=$(echo "$RESPONSE" | grep -i "X-Kong-Custom-Security" || true)
    
    if [ -n "$CUSTOM_HEADER" ]; then
        echo "   ✓ $endpoint has custom headers"
    else
        echo "   ✗ $endpoint missing custom headers"
        ALL_PRESENT=false
    fi
done

if [ "$ALL_PRESENT" = true ]; then
    print_result 0 "Custom headers present on all public endpoints"
else
    print_result 1 "Some endpoints missing custom headers"
fi
echo ""

# Test 7: Verify Headers on Different HTTP Methods
echo "Test 7: Verify Headers on POST Request"
RESPONSE=$(curl -s -i -X POST "$KONG_URL/login" \
    -H "Content-Type: application/json" \
    -d '{"username":"admin","password":"admin123"}' 2>&1)

CUSTOM_HEADER=$(echo "$RESPONSE" | grep -i "X-Kong-Custom-Security" || true)
REQUEST_ID=$(echo "$RESPONSE" | grep -i "X-Request-ID" || true)

if [ -n "$CUSTOM_HEADER" ] && [ -n "$REQUEST_ID" ]; then
    print_result 0 "Custom headers present on POST requests"
else
    print_result 1 "Custom headers missing on POST requests"
fi
echo ""

# Test 8: Check for Standard Kong Headers
echo "Test 8: Verify Standard Kong Headers"
RESPONSE=$(curl -s -i "$KONG_URL/health" 2>&1)
VIA_HEADER=$(echo "$RESPONSE" | grep -i "Via:.*kong" || true)
SERVER_HEADER=$(echo "$RESPONSE" | grep -i "Server:" || true)

if [ -n "$VIA_HEADER" ] || [ -n "$SERVER_HEADER" ]; then
    print_result 0 "Kong proxy headers present"
    [ -n "$VIA_HEADER" ] && echo "   $VIA_HEADER"
    [ -n "$SERVER_HEADER" ] && echo "   $SERVER_HEADER"
else
    print_result 1 "Kong proxy headers not found"
fi
echo ""

# Test 9: Verify CORS Headers (if CORS plugin enabled)
echo "Test 9: Verify CORS Headers on OPTIONS Request"
RESPONSE=$(curl -s -i -X OPTIONS "$KONG_URL/health" \
    -H "Origin: http://example.com" \
    -H "Access-Control-Request-Method: GET" 2>&1)

CORS_ORIGIN=$(echo "$RESPONSE" | grep -i "Access-Control-Allow-Origin" || true)
CORS_METHODS=$(echo "$RESPONSE" | grep -i "Access-Control-Allow-Methods" || true)

if [ -n "$CORS_ORIGIN" ]; then
    print_result 0 "CORS headers present"
    echo "   $CORS_ORIGIN"
    [ -n "$CORS_METHODS" ] && echo "   $CORS_METHODS"
else
    print_result 1 "CORS headers not found (may not be configured)"
fi
echo ""

# Test 10: Verify Custom Headers Don't Leak Sensitive Info
echo "Test 10: Verify Headers Don't Contain Sensitive Information"
RESPONSE=$(curl -s -i "$KONG_URL/health" 2>&1)
SENSITIVE_FOUND=false

# Check for common sensitive patterns
if echo "$RESPONSE" | grep -iq "password\|secret\|key\|token" | grep -v "X-Request-ID"; then
    SENSITIVE_FOUND=true
fi

if [ "$SENSITIVE_FOUND" = false ]; then
    print_result 0 "No sensitive information in custom headers"
else
    print_result 1 "Potential sensitive information found in headers"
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
    echo -e "${GREEN}All custom header tests passed!${NC}"
    echo ""
    echo "Custom Lua Plugin Features Verified:"
    echo "  ✓ X-Kong-Custom-Security header injection"
    echo "  ✓ X-Kong-Plugin-Version header"
    echo "  ✓ X-Request-ID (UUID) generation"
    echo "  ✓ Unique request IDs per request"
    echo "  ✓ Headers on all endpoints (public & protected)"
    echo "  ✓ Headers on all HTTP methods"
    exit 0
else
    echo -e "${RED}Some tests failed. Please check the output above.${NC}"
    exit 1
fi
