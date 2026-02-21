# API Documentation - User Service

## Base URL
- Local: `http://localhost:8000`
- Kong Gateway: `http://localhost:8000` (after Kong deployment)

## Authentication
Most endpoints require JWT authentication via Bearer token in the Authorization header:
```
Authorization: Bearer <your-jwt-token>
```

---

## Endpoints

### 1. Health Check
**GET** `/health`

Check service health and database connectivity.

**Authentication:** Not required

**Response:**
```json
{
  "status": "healthy",
  "service": "user-service",
  "version": "1.0.0",
  "database": "Connected (3 users)"
}
```

**Status Codes:**
- `200 OK` - Service is healthy

---

### 2. Login
**POST** `/login`

Authenticate user and receive JWT token.

**Authentication:** Not required

**Request Body:**
```json
{
  "username": "admin",
  "password": "admin123"
}
```

**Response:**
```json
{
  "access_token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
  "token_type": "bearer",
  "username": "admin",
  "message": "Login successful"
}
```

**Status Codes:**
- `200 OK` - Login successful
- `401 Unauthorized` - Invalid credentials
- `403 Forbidden` - Account inactive

**Test Users:**
| Username | Password |
|----------|----------|
| admin | admin123 |
| user1 | password123 |
| user2 | password456 |

---

### 3. Verify Token
**GET** `/verify`

Verify JWT token validity.

**Authentication:** Not required (but token must be provided to verify)

**Headers:**
```
Authorization: Bearer <your-jwt-token>
```

**Response (Valid Token):**
```json
{
  "valid": true,
  "username": "admin",
  "message": "Token is valid"
}
```

**Response (Invalid Token):**
```json
{
  "valid": false,
  "username": null,
  "message": "Invalid token: Signature has expired"
}
```

**Status Codes:**
- `200 OK` - Token verification completed (check `valid` field)

---

### 4. Get Users
**GET** `/users`

Retrieve list of all users (excluding passwords).

**Authentication:** Required (JWT)

**Headers:**
```
Authorization: Bearer <your-jwt-token>
```

**Response:**
```json
[
  {
    "id": 1,
    "username": "admin",
    "email": "admin@example.com",
    "full_name": "Admin User",
    "is_active": 1,
    "created_at": "2026-01-24 18:00:00"
  },
  {
    "id": 2,
    "username": "user1",
    "email": "user1@example.com",
    "full_name": "Test User One",
    "is_active": 1,
    "created_at": "2026-01-24 18:00:00"
  }
]
```

**Status Codes:**
- `200 OK` - Users retrieved successfully
- `401 Unauthorized` - Missing or invalid JWT token

---

## Authentication Flow

### Step 1: Login
```bash
curl -X POST http://localhost:8000/login \
  -H "Content-Type: application/json" \
  -d '{"username":"admin","password":"admin123"}'
```

**Response:**
```json
{
  "access_token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJhZG1pbiIsImVtYWlsIjoiYWRtaW5AZXhhbXBsZS5jb20iLCJleHAiOjE3MDYxMjM0NTYsImlhdCI6MTcwNjEyMTY1NiwidHlwZSI6ImFjY2VzcyJ9.xyz",
  "token_type": "bearer",
  "username": "admin",
  "message": "Login successful"
}
```

### Step 2: Use Token
```bash
curl http://localhost:8000/users \
  -H "Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9..."
```

---

## Error Responses

### 401 Unauthorized
```json
{
  "detail": "Invalid username or password"
}
```

### 403 Forbidden
```json
{
  "detail": "User account is inactive"
}
```

### 500 Internal Server Error
```json
{
  "error": "Internal server error",
  "detail": "Database connection failed"
}
```

---

## JWT Token Details

**Token Expiration:** 30 minutes

**Token Payload:**
```json
{
  "sub": "admin",
  "email": "admin@example.com",
  "exp": 1706123456,
  "iat": 1706121656,
  "type": "access"
}
```

**Algorithm:** HS256

---

## Testing with Postman

1. Import collection: `tests/postman-collection.json`
2. Set environment variable `base_url` to `http://localhost:8000`
3. Run "Login - Admin" request (JWT token auto-saved)
4. Run other requests (token automatically included)

---

## Testing with curl

### Health Check
```bash
curl http://localhost:8000/health
```

### Login
```bash
curl -X POST http://localhost:8000/login \
  -H "Content-Type: application/json" \
  -d '{"username":"admin","password":"admin123"}'
```

### Verify Token
```bash
curl http://localhost:8000/verify \
  -H "Authorization: Bearer <your-token>"
```

### Get Users
```bash
curl http://localhost:8000/users \
  -H "Authorization: Bearer <your-token>"
```

---

## Interactive Documentation

Once the service is running, visit:
- **Swagger UI:** http://localhost:8000/docs
- **ReDoc:** http://localhost:8000/redoc

These provide interactive API testing and detailed schema information.
