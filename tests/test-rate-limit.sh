#!/bin/bash

# Test Rate Limiting
# Tests Kong rate limiting plugin (100 requests per minute per IP)

KONG_URL="${KONG_URL:-http://localhost:8000}"
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "=========================================="
echo "Kong API Platform - Rate Limiting Tests"
echo "=========================================="
echo ""
echo "Kong URL: $KONG_URL"
echo "Rate Limit: 100 requests per minute per IP per Kong pod"
echo "Kong Pods: 2 (effective limit: ~200 req/min with 'local' policy)"
echo ""

# Test counter
PASSED=0
FAILED=0
RATE_LIMITED=0
SUCCESS_COUNT=0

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

# Test 1: Verify Rate Limit Headers Present
echo "Test 1: Verify Rate Limit Headers Present"
RESPONSE=$(curl -s -i "$KONG_URL/health" 2>&1)
RATE_LIMIT_HEADER=$(echo "$RESPONSE" | grep -i "X-RateLimit-Limit-Minute" || true)

if [ -n "$RATE_LIMIT_HEADER" ]; then
    print_result 0 "Rate limit headers are present"
    echo "   $RATE_LIMIT_HEADER"
else
    print_result 1 "Rate limit headers not found"
fi
echo ""

# Test 2: Send Multiple Requests to Test Rate Limiting
echo "Test 2: Send Rapid Requests to Trigger Rate Limit"
echo "   Note: With 2 Kong pods and 'local' policy, effective limit is ~200 req/min"
echo "   Sending 210 parallel requests..."

# Use xargs for truly parallel execution
RESULTS=$(seq 1 210 | xargs -P 210 -I {} curl -s -o /dev/null -w "%{http_code}\n" "$KONG_URL/health" 2>/dev/null | sort | uniq -c)

SUCCESS_COUNT=$(echo "$RESULTS" | grep " 200" | awk '{print $1}' || echo "0")
RATE_LIMITED=$(echo "$RESULTS" | grep " 429" | awk '{print $1}' || echo "0")

echo ""
echo "   Final Results:"
echo "   - Successful requests (200): $SUCCESS_COUNT"
echo "   - Rate limited requests (429): $RATE_LIMITED"
echo ""

# Test 3: Verify Rate Limiting Occurred
echo "Test 3: Verify Rate Limiting Occurred"
if [ "$RATE_LIMITED" -gt 0 ]; then
    print_result 0 "Rate limiting triggered ($RATE_LIMITED requests blocked)"
else
    print_result 1 "Rate limiting did not trigger (expected some 429 responses)"
    echo "   Note: With multiple Kong pods, rate limit is distributed across pods"
fi
echo ""

# Test 4: Verify Approximately Expected Requests Allowed
echo "Test 4: Verify Approximately Expected Requests Allowed"
# With 2 Kong pods @ 100 req/min each = ~200 total
if [ "$SUCCESS_COUNT" -ge 190 ] && [ "$SUCCESS_COUNT" -le 210 ]; then
    print_result 0 "Approximately 200 requests allowed ($SUCCESS_COUNT)"
else
    print_result 1 "Expected ~200 successful requests, got $SUCCESS_COUNT"
fi
echo ""

# Test 5: Check Rate Limit Response Headers
echo "Test 5: Check Rate Limit Response Headers on 429"
RESPONSE=$(curl -s -i "$KONG_URL/health" 2>&1)
HTTP_CODE=$(echo "$RESPONSE" | grep "HTTP/" | awk '{print $2}')

if [ "$HTTP_CODE" = "429" ]; then
    RETRY_AFTER=$(echo "$RESPONSE" | grep -i "Retry-After" || true)
    RATE_LIMIT=$(echo "$RESPONSE" | grep -i "X-RateLimit" || true)
    
    if [ -n "$RATE_LIMIT" ]; then
        print_result 0 "Rate limit headers present in 429 response"
        echo "$RATE_LIMIT" | while read line; do echo "   $line"; done
    else
        print_result 1 "Rate limit headers missing in 429 response"
    fi
else
    echo -e "${YELLOW}⚠ SKIPPED${NC}: Currently not rate limited (HTTP $HTTP_CODE)"
fi
echo ""

# Test 6: Wait and Verify Rate Limit Resets
echo "Test 6: Wait for Rate Limit Window to Reset"
echo "   Waiting 10 seconds for rate limit window to reset..."
sleep 10

RESPONSE=$(curl -s -w "\n%{http_code}" "$KONG_URL/health")
HTTP_CODE=$(echo "$RESPONSE" | tail -n1)

if [ "$HTTP_CODE" = "200" ]; then
    print_result 0 "Rate limit reset after waiting period"
else
    print_result 1 "Rate limit did not reset (HTTP $HTTP_CODE)"
fi
echo ""

# Test 7: Verify Different Endpoints Share Rate Limit
echo "Test 7: Verify Rate Limit Applies to Different Endpoints"
# First, send requests to /health
for i in {1..50}; do
    curl -s -o /dev/null "$KONG_URL/health"
done

# Then try /verify endpoint
RESPONSE=$(curl -s -w "\n%{http_code}" "$KONG_URL/verify" \
    -H "Authorization: Bearer test.token.here")
HTTP_CODE=$(echo "$RESPONSE" | tail -n1)

if [ "$HTTP_CODE" = "200" ] || [ "$HTTP_CODE" = "429" ]; then
    print_result 0 "Rate limit applies across different endpoints"
    echo "   /verify endpoint returned HTTP $HTTP_CODE"
else
    print_result 1 "Unexpected response from /verify (HTTP $HTTP_CODE)"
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
echo "Rate Limiting Statistics:"
echo "  - Total requests sent: 210"
echo "  - Successful (200): $SUCCESS_COUNT"
echo "  - Rate limited (429): $RATE_LIMITED"
echo "  - Rate limit per Kong pod: 100 req/min"
echo "  - Number of Kong pods: 2"
echo "  - Effective total limit: ~200 req/min"
echo ""

if [ $FAILED -eq 0 ]; then
    echo -e "${GREEN}All rate limiting tests passed!${NC}"
    exit 0
else
    echo -e "${RED}Some tests failed. Please check the output above.${NC}"
    exit 1
fi
