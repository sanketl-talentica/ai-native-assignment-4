import sqlite3
import os
from pathlib import Path
from passlib.context import CryptContext

# Password hashing context
pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")

# Database file path
DB_PATH = os.getenv("DB_PATH", "/app/data/sqlite.db")

def get_db_connection():
    """Get SQLite database connection"""
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    return conn

def init_database():
    """Initialize database with users table and seed data"""
    # Ensure data directory exists
    Path(DB_PATH).parent.mkdir(parents=True, exist_ok=True)
    
    conn = get_db_connection()
    cursor = conn.cursor()
    
    # Create users table
    cursor.execute("""
        CREATE TABLE IF NOT EXISTS users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT UNIQUE NOT NULL,
            email TEXT UNIQUE NOT NULL,
            hashed_password TEXT NOT NULL,
            full_name TEXT,
            is_active INTEGER DEFAULT 1,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )
    """)
    
    # Check if users already exist
    cursor.execute("SELECT COUNT(*) FROM users")
    count = cursor.fetchone()[0]
    
    if count == 0:
        # Seed initial users
        test_users = [
            {
                "username": "admin",
                "email": "admin@example.com",
                "password": "admin123",
                "full_name": "Admin User"
            },
            {
                "username": "user1",
                "email": "user1@example.com",
                "password": "password123",
                "full_name": "Test User One"
            },
            {
                "username": "user2",
                "email": "user2@example.com",
                "password": "password456",
                "full_name": "Test User Two"
            }
        ]
        
        for user in test_users:
            hashed_password = pwd_context.hash(user["password"])
            cursor.execute("""
                INSERT INTO users (username, email, hashed_password, full_name)
                VALUES (?, ?, ?, ?)
            """, (user["username"], user["email"], hashed_password, user["full_name"]))
        
        conn.commit()
        print(f"✅ Database initialized with {len(test_users)} test users")
    else:
        print(f"✅ Database already initialized with {count} users")
    
    conn.close()

def get_user_by_username(username: str):
    """Get user by username"""
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute("SELECT * FROM users WHERE username = ?", (username,))
    user = cursor.fetchone()
    conn.close()
    return dict(user) if user else None

def get_all_users():
    """Get all users (excluding password)"""
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute("SELECT id, username, email, full_name, is_active, created_at FROM users")
    users = cursor.fetchall()
    conn.close()
    return [dict(user) for user in users]

def verify_password(plain_password: str, hashed_password: str) -> bool:
    """Verify password against hash"""
    return pwd_context.verify(plain_password, hashed_password)

def create_user(username: str, email: str, password: str, full_name: str = None):
    """Create a new user"""
    conn = get_db_connection()
    cursor = conn.cursor()
    
    # Check if username already exists
    cursor.execute("SELECT id FROM users WHERE username = ?", (username,))
    if cursor.fetchone():
        conn.close()
        raise ValueError(f"Username '{username}' already exists")
    
    # Check if email already exists
    cursor.execute("SELECT id FROM users WHERE email = ?", (email,))
    if cursor.fetchone():
        conn.close()
        raise ValueError(f"Email '{email}' already exists")
    
    # Hash password
    hashed_password = pwd_context.hash(password)
    
    # Insert new user
    cursor.execute("""
        INSERT INTO users (username, email, hashed_password, full_name)
        VALUES (?, ?, ?, ?)
    """, (username, email, hashed_password, full_name))
    
    user_id = cursor.lastrowid
    conn.commit()
    
    # Get the created user
    cursor.execute("SELECT id, username, email, full_name, is_active, created_at FROM users WHERE id = ?", (user_id,))
    user = cursor.fetchone()
    conn.close()
    
    return dict(user)
