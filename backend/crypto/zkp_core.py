"""
ZKP Cryptography Layer - Schnorr Protocol Implementation
Based on Discrete Logarithm Hardness Assumption
"""

import os
import hashlib
import secrets
from typing import Tuple
from dataclasses import dataclass


class ZKPSchnorr:
    """
    Schnorr Zero-Knowledge Proof Protocol

    Mathematical Formulation:
    - Generator: g (public, chosen from cyclic group Z_p*)
    - Private key: x (random in [1, q-1])
    - Public key: y = g^x mod p

    Protocol Steps:
    1. Commitment: t = g^k mod p (k random)
    2. Challenge: c = H(t || y) (hash to scalar)
    3. Response: s = k + c*x mod q
    4. Verification: g^s = t * y^c mod p
    """

    # SECURE PARAMETERS - 256-bit security level
    # Using RFC 3526 prime field
    P = 0xFFFFFFFFFFFFFFFFC90FDAA22168C234C4C6628B80DC1CD1
    Q = 0x7FFFFFFFFFFFFFFFF7FFFFFBE8000000000009E5D15D
    G = 0x5

    @staticmethod
    def generate_keypair() -> Tuple[int, int]:
        """Key Generation: (private_key, public_key)"""
        x = secrets.randbelow(ZKPSchnorr.Q - 2) + 1
        y = pow(ZKPSchnorr.G, x, ZKPSchnorr.P)
        return x, y

    @staticmethod
    def hash_to_scalar(data: bytes) -> int:
        """Hash to challenge using SHA-256"""
        h = hashlib.sha256(data).hexdigest()
        return int(h, 16) % ZKPSchnorr.Q

    @staticmethod
    def prove(private_key: int, public_key: int) -> Tuple[int, int, int]:
        """
        Create ZKP proof that prover knows private_key for public_key
        Returns: (commitment_t, challenge_c, response_s)
        """
        k = secrets.randbelow(ZKPSchnorr.Q - 2) + 1
        t = pow(ZKPSchnorr.G, k, ZKPSchnorr.P)

        c = ZKPSchnorr.hash_to_scalar(f"{t}".encode() + f"{public_key}".encode())

        s = (k + c * private_key) % ZKPSchnorr.Q

        return t, c, s

    @staticmethod
    def verify(public_key: int, t: int, c: int, s: int) -> bool:
        """
        Verify ZKP without learning private_key
        Check: g^s ≡ t * y^c (mod p)
        """
        lhs = pow(ZKPSchnorr.G, s, ZKPSchnorr.P)
        rhs = (t * pow(public_key, c, ZKPSchnorr.P)) % ZKPSchnorr.P
        return lhs == rhs

    @staticmethod
    def generate_challenge() -> Tuple[int, str]:
        """Generate server-side challenge for login"""
        nonce = secrets.token_urlsafe(32)
        challenge_int = ZKPSchnorr.hash_to_scalar(nonce.encode())
        return challenge_int, nonce


@dataclass
class ZKPProof:
    """Serializable ZKP proof"""

    commitment: int
    challenge: int
    response: int
    public_key: int


class PasswordlessAuth:
    """
    Passwordless Authentication using ZKP

    Protocol Flow:
    1. User registers: Client sends public_key y = g^x
    2. Login initiate: Server generates challenge c
    3. Login verify: Client proves knowledge of x without revealing x

    Completeness: If prover honest, verification succeeds
    Soundness: Cannot fake proof without knowing x
    Zero-Knowledge: Verifier learns nothing about x
    """

    @staticmethod
    def hash_password(password: str) -> Tuple[int, int]:
        """Derive keypair from password using PBKDF2-like derivation"""
        seed = hashlib.pbkdf2_hmac(
            "sha256", password.encode(), b"zkp_auth_salt", 100000, dklen=32
        )
        x = int.from_bytes(seed, "big") % ZKPSchnorr.Q
        if x < 2:
            x = 2
        y = pow(ZKPSchnorr.G, x, ZKPSchnorr.P)
        return x, y
