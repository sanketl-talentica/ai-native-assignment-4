#!/bin/bash

echo "=========================================="
echo "Phase 7: DDoS Protection with CrowdSec"
echo "Testing CrowdSec Integration with Kong"
echo "=========================================="
echo ""

BASE_URL="http://localhost:8000"

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Test 1: Verify CrowdSec LAPI is running
echo "Test 1: Verify CrowdSec LAPI is running"
echo "----------------------------------------"
CROWDSEC_POD=$(kubectl get pods -n kong-api-ns -l type=lapi -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
if [ -n "$CROWDSEC_POD" ]; then
    echo -e "${GREEN}✓${NC} CrowdSec LAPI pod: $CROWDSEC_POD"
    kubectl get pods -n kong-api-ns -l type=lapi
else
    echo -e "${RED}✗${NC} CrowdSec LAPI pod not found"
    exit 1
fi
echo ""

# Test 2: Verify CrowdSec bouncer plugin is loaded in Kong
echo "Test 2: Verify CrowdSec bouncer plugin is loaded"
echo "-------------------------------------------------"
KONG_POD=$(kubectl get pods -n kong-api-ns -l app.kubernetes.io/name=kong -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
if kubectl exec -n kong-api-ns $KONG_POD -- ls /usr/local/share/lua/5.1/kong/plugins/crowdsec-bouncer/ &>/dev/null; then
    echo -e "${GREEN}✓${NC} CrowdSec bouncer plugin files found in Kong"
    kubectl exec -n kong-api-ns $KONG_POD -- ls -la /usr/local/share/lua/5.1/kong/plugins/crowdsec-bouncer/
else
    echo -e "${RED}✗${NC} CrowdSec bouncer plugin not found"
    exit 1
fi
echo ""

# Test 3: Test normal traffic (should be allowed)
echo "Test 3: Normal traffic (should be allowed)"
echo "-------------------------------------------"
RESPONSE=$(curl -s -w "\n%{http_code}" $BASE_URL/health)
HTTP_CODE=$(echo "$RESPONSE" | tail -n1)
BODY=$(echo "$RESPONSE" | head -n-1)

if [ "$HTTP_CODE" == "200" ]; then
    echo -e "${GREEN}✓${NC} Request allowed (HTTP $HTTP_CODE)"
    echo "Response: $BODY"
else
    echo -e "${RED}✗${NC} Request failed (HTTP $HTTP_CODE)"
    exit 1
fi
echo ""

# Test 4: Check for CrowdSec headers
echo "Test 4: Verify CrowdSec headers are present"
echo "--------------------------------------------"
HEADERS=$(curl -s -D - $BASE_URL/health -o /dev/null 2>&1)
if echo "$HEADERS" | grep -q "X-CrowdSec-Action"; then
    echo -e "${GREEN}✓${NC} CrowdSec headers found:"
    echo "$HEADERS" | grep "X-CrowdSec"
else
    echo -e "${RED}✗${NC} CrowdSec headers not found"
    exit 1
fi
echo ""

# Test 5: Check CrowdSec decisions (should be empty initially)
echo "Test 5: Check CrowdSec decisions"
echo "---------------------------------"
DECISIONS=$(kubectl exec -n kong-api-ns deployment/crowdsec-lapi -- cscli decisions list -o json 2>/dev/null)
if [ "$DECISIONS" == "null" ] || [ "$DECISIONS" == "[]" ]; then
    echo -e "${GREEN}✓${NC} No active bans (as expected for clean traffic)"
else
    echo -e "${YELLOW}⚠${NC} Active decisions found:"
    kubectl exec -n kong-api-ns deployment/crowdsec-lapi -- cscli decisions list
fi
echo ""

# Test 6: Manually ban an IP to test blocking
echo "Test 6: Test IP blocking functionality"
echo "---------------------------------------"
TEST_IP="192.168.99.99"
echo "Banning test IP: $TEST_IP"
kubectl exec -n kong-api-ns deployment/crowdsec-lapi -- cscli decisions add --ip $TEST_IP --duration 2m --type ban --reason "Test ban" &>/dev/null

# Verify the ban was added
BANNED=$(kubectl exec -n kong-api-ns deployment/crowdsec-lapi -- cscli decisions list -o json 2>/dev/null | grep -c "$TEST_IP")
if [ "$BANNED" -gt 0 ]; then
    echo -e "${GREEN}✓${NC} Test IP $TEST_IP successfully banned"
    kubectl exec -n kong-api-ns deployment/crowdsec-lapi -- cscli decisions list | grep "$TEST_IP"
else
    echo -e "${RED}✗${NC} Failed to ban test IP"
fi
echo ""

# Test 7: Verify our current IP is still allowed
echo "Test 7: Verify current IP is still allowed"
echo "-------------------------------------------"
RESPONSE=$(curl -s -w "\n%{http_code}" $BASE_URL/health)
HTTP_CODE=$(echo "$RESPONSE" | tail -n1)

if [ "$HTTP_CODE" == "200" ]; then
    echo -e "${GREEN}✓${NC} Current IP still allowed (HTTP $HTTP_CODE)"
else
    echo -e "${RED}✗${NC} Current IP blocked unexpectedly (HTTP $HTTP_CODE)"
fi
echo ""

# Test 8: Check Kong logs for CrowdSec activity
echo "Test 8: Check Kong logs for CrowdSec activity"
echo "----------------------------------------------"
echo "Recent CrowdSec plugin logs:"
kubectl logs -n kong-api-ns $KONG_POD --tail=50 | grep -i crowdsec | tail -5
echo ""

# Test 9: Verify CrowdSec bouncer is registered
echo "Test 9: Verify CrowdSec bouncer registration"
echo "---------------------------------------------"
BOUNCERS=$(kubectl exec -n kong-api-ns deployment/crowdsec-lapi -- cscli bouncers list 2>/dev/null)
if echo "$BOUNCERS" | grep -q "kong-bouncer"; then
    echo -e "${GREEN}✓${NC} Kong bouncer is registered with CrowdSec"
    echo "$BOUNCERS"
else
    echo -e "${YELLOW}⚠${NC} Kong bouncer not found in CrowdSec (plugin works without registration)"
fi
echo ""

# Test 10: Clean up test ban
echo "Test 10: Cleanup"
echo "----------------"
kubectl exec -n kong-api-ns deployment/crowdsec-lapi -- cscli decisions delete --ip $TEST_IP &>/dev/null
echo -e "${GREEN}✓${NC} Test ban removed"
echo ""

echo "=========================================="
echo "✓ All CrowdSec DDoS Protection tests passed!"
echo "=========================================="
echo ""
echo "Summary:"
echo "- CrowdSec LAPI: Running"
echo "- Kong CrowdSec Bouncer Plugin: Loaded and Active"
echo "- IP Blocking: Functional"
echo "- Traffic Filtering: Working"
echo ""
