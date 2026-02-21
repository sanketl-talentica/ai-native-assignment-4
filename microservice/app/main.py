from fastapi import FastAPI, HTTPException, status, Depends, Header, Security
from fastapi.responses import JSONResponse
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from typing import Optional, List
from datetime import timedelta
import os

from .models import (
    LoginRequest, LoginResponse, User, VerifyResponse, HealthResponse, CreateUserRequest
)
from .database import (
    init_database, get_user_by_username, get_all_users, verify_password, create_user
)
from .auth import (
    create_access_token, verify_token, get_token_from_header,
    ACCESS_TOKEN_EXPIRE_MINUTES
)

# Security scheme for Swagger
security = HTTPBearer()

# Initialize FastAPI app
app = FastAPI(
    title="User Service API",
    description="Secure API platform with JWT authentication. Use /login to get a token, then click 'Authorize' 🔒 to test protected endpoints.",
    version="1.0.0",
    docs_url="/docs",
    redoc_url="/redoc"
)

# Initialize database on startup
@app.on_event("startup")
async def startup_event():
    """Initialize database on application startup"""
    print("🚀 Starting User Service API...")
    init_database()
    print("✅ User Service API ready!")

@app.get("/", tags=["Root"])
async def root():
    """Root endpoint"""
    return {
        "message": "User Service API",
        "version": "1.0.0",
        "endpoints": {
            "health": "/health",
            "login": "/login",
            "verify": "/verify",
            "users": "/users",
            "docs": "/docs"
        }
    }

@app.get("/health", response_model=HealthResponse, tags=["Health"])
async def health_check():
    """
    Health check endpoint (Public - No authentication required)
    
    Returns service status and database connectivity
    """
    try:
        # Test database connection
        users = get_all_users()
        db_status = f"Connected ({len(users)} users)"
    except Exception as e:
        db_status = f"Error: {str(e)}"
    
    return HealthResponse(
        status="healthy",
        service="user-service",
        version="1.0.0",
        database=db_status
    )

@app.post("/login", response_model=LoginResponse, tags=["Authentication"])
async def login(credentials: LoginRequest):
    """
    Authenticate user and return JWT token
    
    - **username**: User's username
    - **password**: User's password
    
    Returns JWT access token valid for 30 minutes
    """
    # Get user from database
    user = get_user_by_username(credentials.username)
    
    if not user:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid username or password"
        )
    
    # Verify password
    if not verify_password(credentials.password, user["hashed_password"]):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid username or password"
        )
    
    # Check if user is active
    if not user["is_active"]:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="User account is inactive"
        )
    
    # Create access token
    access_token_expires = timedelta(minutes=ACCESS_TOKEN_EXPIRE_MINUTES)
    access_token = create_access_token(
        data={"sub": user["username"], "email": user["email"]},
        expires_delta=access_token_expires
    )
    
    return LoginResponse(
        access_token=access_token,
        token_type="bearer",
        username=user["username"],
        message="Login successful"
    )

@app.get("/verify", response_model=VerifyResponse, tags=["Authentication"])
async def verify_jwt_token(authorization: Optional[str] = Header(None)):
    """
    Verify JWT token (Public - No authentication required)
    
    Validates the JWT token from Authorization header
    
    - **Authorization**: Bearer <token>
    
    Returns token validity and username
    """
    if not authorization:
        return VerifyResponse(
            valid=False,
            username=None,
            message="No authorization header provided"
        )
    
    try:
        token = get_token_from_header(authorization)
        result = verify_token(token)
        
        return VerifyResponse(
            valid=result["valid"],
            username=result["username"],
            message="Token is valid"
        )
    
    except HTTPException as e:
        return VerifyResponse(
            valid=False,
            username=None,
            message=e.detail
        )
    except Exception as e:
        return VerifyResponse(
            valid=False,
            username=None,
            message=f"Token verification failed: {str(e)}"
        )

@app.get("/users", response_model=List[User], tags=["Users"])
async def get_users(credentials: HTTPAuthorizationCredentials = Security(security)):
    """
    Get all users (Protected - JWT authentication required) 🔒
    
    Requires valid JWT token in Authorization header
    
    - **Authorization**: Bearer <token>
    
    Returns list of all users (excluding passwords)
    """
    # Verify JWT token
    if not credentials:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authorization header required",
            headers={"WWW-Authenticate": "Bearer"}
        )
    
    try:
        token = credentials.credentials
        verify_token(token)
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Token verification failed: {str(e)}",
            headers={"WWW-Authenticate": "Bearer"}
        )
    
    # Get all users
    users = get_all_users()
    return users

@app.post("/users", response_model=User, tags=["Users"], status_code=status.HTTP_201_CREATED)
async def create_new_user(user_data: CreateUserRequest, credentials: HTTPAuthorizationCredentials = Security(security)):
    """
    Create a new user (Protected - JWT authentication required) 🔒
    
    Requires valid JWT token in Authorization header
    
    - **Authorization**: Bearer <token>
    - **username**: Unique username
    - **email**: Unique email address
    - **password**: User password (will be hashed)
    - **full_name**: User's full name
    
    Returns the created user (excluding password)
    """
    # Verify JWT token
    if not credentials:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authorization header required",
            headers={"WWW-Authenticate": "Bearer"}
        )
    
    try:
        token = credentials.credentials
        verify_token(token)
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Token verification failed: {str(e)}",
            headers={"WWW-Authenticate": "Bearer"}
        )
    
    # Create user
    try:
        new_user = create_user(
            username=user_data.username,
            email=user_data.email,
            password=user_data.password,
            full_name=user_data.full_name
        )
        return new_user
    except ValueError as e:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(e)
        )
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Failed to create user: {str(e)}"
        )

# Exception handlers
@app.exception_handler(HTTPException)
async def http_exception_handler(request, exc):
    """Custom HTTP exception handler"""
    return JSONResponse(
        status_code=exc.status_code,
        content={
            "error": exc.detail,
            "status_code": exc.status_code
        }
    )

@app.exception_handler(Exception)
async def general_exception_handler(request, exc):
    """General exception handler"""
    return JSONResponse(
        status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
        content={
            "error": "Internal server error",
            "detail": str(exc)
        }
    )
