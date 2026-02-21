# User Service Microservice

FastAPI microservice with JWT authentication and SQLite database.

## Quick Start

```bash
# Run locally
pip install -r app/requirements.txt
uvicorn app.main:app --reload

# Build Docker image
docker build -t user-service:v1.0 .

# Run container
docker run -p 8000:8000 user-service:v1.0
```

## API Endpoints

| Endpoint | Method | Auth | Description |
|----------|--------|------|-------------|
| `/health` | GET | No | Health check |
| `/login` | POST | No | Get JWT token |
| `/verify` | GET | No | Verify JWT token |
| `/users` | GET | Yes | List all users |

## Test Users

| Username | Password |
|----------|----------|
| admin | admin123 |
| user1 | password123 |
| user2 | password456 |

## Documentation

- Swagger UI: http://localhost:8000/docs
- Postman Collection: `../tests/postman-collection.json`
