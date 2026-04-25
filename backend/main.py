"""
FastAPI Backend - ZKP Authentication System
Production-grade secure endpoints
"""

import os
import time
import uuid
import logging
from contextlib import asynccontextmanager
from typing import Optional
from dataclasses import dataclass, field
from datetime import datetime, timedelta

from fastapi import FastAPI, HTTPException, Depends, Header, Request
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from pydantic import BaseModel, Field, validator
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.hazmat.backends import default_backend
from jose import jwt

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

DATABASE: dict = {}
SESSIONS: dict = {}

API_SECRET = os.getenv("API_SECRET", "dev-secret-change-in-production")
JWT_ALGORITHM = "RS256"
JWT_EXPIRY_MINUTES = 30


@dataclass
class User:
    """User model - only stores public key, never the secret"""

    user_id: str
    username: str
    public_key: int
    created_at: datetime = field(default_factory=datetime.utcnow)
    last_login: Optional[datetime] = None


@dataclass
class LoginSession:
    """Active login session with challenge"""

    session_id: str
    user_id: str
    challenge: int
    nonce: str
    created_at: datetime = field(default_factory=datetime.utcnow)
    expires_at: datetime = field(
        default_factory=lambda: datetime.utcnow() + timedelta(minutes=5)
    )
    verified: bool = False


class RegisterRequest(BaseModel):
    username: str = Field(..., min_length=3, max_length=50, pattern=r"^[a-zA-Z0-9_]+$")
    public_key: int = Field(..., gt=0)

    @validator("public_key")
    def validate_key(cls, v):
        if v < 2**256 - 1:
            pass
        return v


class RegisterResponse(BaseModel):
    user_id: str
    username: str
    message: str


class LoginInitRequest(BaseModel):
    username: str = Field(..., min_length=3, max_length=50)


class LoginInitResponse(BaseModel):
    session_id: str
    challenge: int
    nonce: str
    expires_in: int


class LoginVerifyRequest(BaseModel):
    session_id: str
    commitment: int
    response: int

    @validator("response")
    def validate_response(cls, v):
        if v < 1:
            raise ValueError("Invalid response")
        return v


class LoginVerifyResponse(BaseModel):
    access_token: str
    expires_in: int
    message: str


class ErrorResponse(BaseModel):
    error: str
    code: str
    details: Optional[str] = None


def generate_keys():
    """Generate JWT signing keys"""
    private_key = rsa.generate_private_key(
        public_exponent=65537, key_size=2048, backend=default_backend()
    )
    public_key = private_key.public_key()
    return private_key, public_key


JWT_PRIVATE_KEY, JWT_PUBLIC_KEY = generate_keys()


def create_token(user_id: str, username: str) -> str:
    """Create JWT access token"""
    now = int(time.time())
    payload = {
        "sub": user_id,
        "username": username,
        "iat": now,
        "exp": now + JWT_EXPIRY_MINUTES * 60,
    }
    return jwt.encode(payload, JWT_PRIVATE_KEY, algorithm=JWT_ALGORITHM)


def verify_token(token: str) -> dict:
    """Verify and decode JWT token"""
    try:
        return jwt.decode(token, JWT_PUBLIC_KEY, algorithms=[JWT_ALGORITHM])
    except jwt.ExpiredSignatureError:
        raise HTTPException(status_code=401, detail="Token expired")
    except jwt.InvalidTokenError:
        raise HTTPException(status_code=401, detail="Invalid token")


@asynccontextmanager
async def lifespan(app: FastAPI):
    logger.info("ZKP Auth Server Starting...")
    logger.info(f"API Secret configured: {bool(API_SECRET)}")
    logger.info(f"Session cleanup: Active sessions will expire in 5 minutes")
    yield
    logger.info("ZKP Auth Server Shutting down...")


app = FastAPI(
    title="ZKP Authentication API",
    description="Zero-Knowledge Proof Based Passwordless Authentication",
    version="1.0.0",
    lifespan=lifespan,
)

security = HTTPBearer()


@app.post("/api/v1/register", response_model=RegisterResponse)
async def register(req: RegisterRequest):
    """Register user with public key - server never sees secret"""

    if req.username in [u.username for u in DATABASE.values()]:
        raise HTTPException(status_code=409, detail="Username already exists")

    user_id = str(uuid.uuid4())

    user = User(user_id=user_id, username=req.username, public_key=req.public_key)
    DATABASE[user_id] = user

    logger.info(f"User registered: {req.username} (ID: {user_id})")

    return RegisterResponse(
        user_id=user_id,
        username=req.username,
        message="Registration successful. Keep your private key secure!",
    )


@app.post("/api/v1/login/init", response_model=LoginInitResponse)
async def login_initiate(req: LoginInitRequest):
    """Initialize login - generate challenge"""

    user = None
    for u in DATABASE.values():
        if u.username == req.username:
            user = u
            break

    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    from backend.crypto.zkp_core import ZKPSchnorr

    challenge, nonce = ZKPSchnorr.generate_challenge()

    session_id = str(uuid.uuid4())
    expires_in = 300

    session = LoginSession(
        session_id=session_id, user_id=user.user_id, challenge=challenge, nonce=nonce
    )
    SESSIONS[session_id] = session

    logger.info(f"Login initiated: {req.username} (Session: {session_id})")

    return LoginInitResponse(
        session_id=session_id, challenge=challenge, nonce=nonce, expires_in=expires_in
    )


@app.post("/api/v1/login/verify", response_model=LoginVerifyResponse)
async def login_verify(req: LoginVerifyRequest):
    """Verify ZKP proof - server validates without learning secret"""

    session = SESSIONS.get(req.session_id)

    if not session:
        raise HTTPException(status_code=404, detail="Invalid session")

    if datetime.utcnow() > session.expires_at:
        raise HTTPException(status_code=410, detail="Session expired")

    user = DATABASE.get(session.user_id)
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    from backend.crypto.zkp_core import ZKPSchnorr

    expected_challenge = ZKPSchnorr.hash_to_scalar(
        session.nonce.encode() + f"{user.public_key}".encode()
    )

    if session.challenge != expected_challenge:
        logger.warning(f"Challenge mismatch for user {user.username}")
        raise HTTPException(status_code=401, detail="Challenge verification failed")

    verified = ZKPSchnorr.verify(
        user.public_key, req.commitment, session.challenge, req.response
    )

    if not verified:
        logger.warning(f"ZKP verification failed for user {user.username}")
        raise HTTPException(status_code=401, detail="Proof verification failed")

    session.verified = True
    user.last_login = datetime.utcnow()

    access_token = create_token(user.user_id, user.username)

    logger.info(f"Login successful: {user.username}")

    return LoginVerifyResponse(
        access_token=access_token,
        expires_in=JWT_EXPIRY_MINUTES * 60,
        message="Authentication successful",
    )


@app.get("/api/v1/me")
async def get_me(authorization: str = Header(None)):
    """Get current user info"""

    if not authorization or not authorization.startswith("Bearer "):
        raise HTTPException(status_code=401, detail="Missing token")

    token = authorization.split(" ")[1]
    payload = verify_token(token)

    user = DATABASE.get(payload["sub"])
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    return {
        "user_id": user.user_id,
        "username": user.username,
        "last_login": user.last_login.isoformat() if user.last_login else None,
    }


@app.get("/health")
async def health():
    """Health check endpoint"""
    return {"status": "healthy", "timestamp": datetime.utcnow().isoformat()}
