#!/bin/bash

echo "=========================================="
echo "Testing User Creation API"
echo "=========================================="
echo ""

# Step 1: Login to get JWT token
echo "Step 1: Login as admin..."
TOKEN=$(curl -s -X POST http://localhost:8000/login \
  -H "Content-Type: application/json" \
  -d '{"username":"admin","password":"admin123"}' | jq -r '.access_token')

if [ -z "$TOKEN" ] || [ "$TOKEN" == "null" ]; then
    echo "❌ Failed to get token"
    exit 1
fi

echo "✅ Token obtained: ${TOKEN:0:50}..."
echo ""

# Step 2: Create a new user
echo "Step 2: Creating new user..."
CREATE_RESPONSE=$(curl -s -X POST http://localhost:8000/users \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer $TOKEN" \
  -d '{
    "username": "testuser",
    "email": "testuser@example.com",
    "password": "testpass123",
    "full_name": "Test User"
  }')

echo "$CREATE_RESPONSE" | jq
echo ""

# Check if user was created
if echo "$CREATE_RESPONSE" | jq -e '.id' > /dev/null 2>&1; then
    echo "✅ User created successfully!"
    USER_ID=$(echo "$CREATE_RESPONSE" | jq -r '.id')
    echo "   User ID: $USER_ID"
    echo "   Username: $(echo "$CREATE_RESPONSE" | jq -r '.username')"
    echo "   Email: $(echo "$CREATE_RESPONSE" | jq -r '.email')"
else
    echo "❌ Failed to create user"
    echo "Response: $CREATE_RESPONSE"
fi
echo ""

# Step 3: Verify user was added via API
echo "Step 3: Fetching all users via API..."
USERS=$(curl -s http://localhost:8000/users \
  -H "Authorization: Bearer $TOKEN")

echo "$USERS" | jq
echo ""

# Check if new user exists in the list
if echo "$USERS" | jq -e '.[] | select(.username=="testuser")' > /dev/null 2>&1; then
    echo "✅ User 'testuser' found in API response!"
else
    echo "❌ User 'testuser' NOT found in API response"
fi
echo ""

# Step 4: Verify in actual database
echo "Step 4: Checking actual database..."
POD=$(kubectl get pods -n kong-api-ns -l app=user-service -o jsonpath='{.items[0].metadata.name}')
echo "Using pod: $POD"
echo ""

echo "Database contents:"
kubectl exec -n kong-api-ns $POD -- sqlite3 /app/data/sqlite.db "SELECT id, username, email, full_name, is_active, created_at FROM users;" 2>/dev/null

echo ""
if kubectl exec -n kong-api-ns $POD -- sqlite3 /app/data/sqlite.db "SELECT username FROM users WHERE username='testuser';" 2>/dev/null | grep -q "testuser"; then
    echo "✅ User 'testuser' found in database!"
else
    echo "❌ User 'testuser' NOT found in database"
fi

echo ""
echo "=========================================="
echo "Test Complete!"
echo "=========================================="
