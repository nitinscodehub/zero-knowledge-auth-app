# ZKP Authentication System - Technical Documentation

## Cryptographic Foundation

### Schnorr Zero-Knowledge Proof Protocol

Mathematical basis: Discrete Logarithm Hardness

```
Let G = <g> be a cyclic group of prime order q
Let x ∈ ℤ_q be the private key (secret)
Let y = g^x ∈ G be the public key

Prover wants to convince Verifier knowledge of x
WITHOUT revealing x
```

### Protocol Steps

1. **Commitment Phase**
   - Prover chooses random k ∈ ℤ_q
   - Prover computes t = g^k
   - Prover sends t to Verifier

2. **Challenge Phase**
   - Verifier computes challenge c = H(t ‖ y)
   - H = cryptographic hash function (SHA-256)

3. **Response Phase**
   - Prover computes s = k + c·x (mod q)
   - Prover sends s to Verifier

4. **Verification Phase**
   - Verifier checks: g^s ≟ t · y^c (mod p)
   
Mathematical proof:
```
g^s = g^(k + c·x) = g^k · g^(c·x) = t · (g^x)^c = t · y^c ✓
```

### Security Properties

| Property | Description |
|----------|-------------|
| **Completeness** | If P knows x, always accepts |
| **Soundness** | If P doesn't know x, cannot fool V |
| **Zero-Knowledge** | V learns nothing about x |

### Hardness Assumption

Relies on **Discrete Logarithm Problem (DLP)**:
- Given g and y = g^x, compute x
- No known polynomial-time quantum algorithm
- Provides ~128-bit security against classical attacks

## API Endpoints

```
POST /api/v1/register
  Input:  { username, public_key }
  Output: { user_id, username, message }
  Error:  409 if username exists

POST /api/v1/login/init
  Input:  { username }
  Output: { session_id, challenge, nonce, expires_in }
  Error:  404 if user not found

POST /api/v1/login/verify
  Input:  { session_id, commitment, response }
  Output: { access_token, expires_in, message }
  Errors: 404, 410 (expired), 401 (invalid proof)

GET /api/v1/me
  Header: Authorization: Bearer <token>
  Output: { user_id, username, last_login }

GET /health
  Output: { status, timestamp }
```

## Database Schema

**Users Table:**
```python
{
  "user_id": UUID,
  "username": str (unique),
  "public_key": int,
  "created_at": datetime,
  "last_login": datetime | null
}
```

**Sessions Table:**
```python
{
  "session_id": UUID,
  "user_id": UUID FK,
  "challenge": int,
  "nonce": str,
  "created_at": datetime,
  "expires_at": datetime,
  "verified": bool
}
```

## Security Controls

| Control | Implementation |
|---------|----------------|
| Input Validation | Pydantic models with constraints |
| Session Expiry | 5-minute TTL |
| Token Expiry | 30-minute JWT |
| Secure Storage | Flutter Secure Storage (Keystore) |
| HTTPS | Required for production |
| Rate Limiting | Implement at edge |
| Logging | Structured JSON logs |