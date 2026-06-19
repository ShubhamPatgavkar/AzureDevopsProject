# What is a Wheel?

## Simple Analogy

```
Source code (.tar.gz)  =  Raw ingredients (need cooking)
Wheel (.whl)           =  Pre-cooked meal (just serve)
```

---

## Technical Definition

A **wheel** (`.whl` file) is Python's **pre-built package format**. It's just a ZIP file with a `.whl` extension.

```
Flask-3.0.3-py3-none-any.whl        ← pure Python (works everywhere)
pyodbc-5.1.0-cp312-cp312-linux_x86_64.whl  ← compiled for specific OS/Python
```

---

## What Happens WITHOUT Wheels

```dockerfile
# This would happen in your runtime image:
pip install pyodbc==5.1.0

# pip downloads source code (.tar.gz)
# pip needs gcc/g++ to COMPILE C extensions
# Compilation happens INSIDE your final image
# gcc/g++ stay installed → +200 MB bloat
```

---

## What Happens WITH Wheels (your Dockerfile)

```dockerfile
# ── Stage 1: Builder (has gcc) ──
pip wheel --wheel-dir /wheels -r requirements.txt
#    ↓
#    Compiles everything → saves as .whl files
#    /wheels/
#    ├── Flask-3.0.3-py3-none-any.whl
#    ├── pyodbc-5.1.0-cp312-cp312-linux_x86_64.whl  ← pre-compiled
#    ├── gunicorn-22.0.0-py3-none-any.whl
#    └── ... (all dependencies)

# ── Stage 2: Runtime (NO gcc) ──
pip install --no-index --find-links=/wheels /wheels/*
#    ↓
#    Just UNPACKS the .whl files (like unzipping)
#    No compilation needed
#    No gcc needed
#    Fast, small image
```

---

## Visual Flow

```
┌─────────────────────────────────────────────────────┐
│  BUILDER STAGE (thrown away after build)             │
│                                                     │
│  python:3.12-slim + gcc + g++ + unixodbc-dev        │
│                                                     │
│  requirements.txt                                   │
│       │                                             │
│       ▼                                             │
│  pip wheel --wheel-dir /wheels                      │
│       │                                             │
│       ▼                                             │
│  /wheels/                                           │
│  ├── Flask-3.0.3-py3-none-any.whl                  │
│  ├── pyodbc-5.1.0-cp312-cp312-linux_x86_64.whl     │
│  ├── cryptography-42.0-cp312-linux_x86_64.whl       │
│  └── ... (30 wheel files)                           │
│                                                     │
└──────────────────────┬──────────────────────────────┘
                       │  COPY --from=builder /wheels
                       ▼
┌─────────────────────────────────────────────────────┐
│  RUNTIME STAGE (final image)                        │
│                                                     │
│  python:3.12-slim  (NO gcc, NO g++)                 │
│                                                     │
│  pip install /wheels/*                              │
│       │                                             │
│       ▼                                             │
│  Just unzips .whl files → done                      │
│  No compilation, no build tools                     │
│                                                     │
└─────────────────────────────────────────────────────┘
```

---

## Why This Matters for `pyodbc` Specifically

```
pyodbc is written in C++
         │
         ▼
┌─────────────────────────────────────┐
│  Without wheel strategy:            │
│  Runtime image needs:               │
│    gcc        → 50 MB              │
│    g++        → 60 MB              │
│    unixodbc-dev → 5 MB             │
│    build time → 30+ seconds        │
│                                     │
│  Total waste: ~115 MB              │
└─────────────────────────────────────┘

┌─────────────────────────────────────┐
│  With wheel strategy:               │
│  Runtime image needs:               │
│    pyodbc.whl → 0.5 MB (pre-built) │
│    unixodbc   → 2 MB (runtime only)│
│    gcc        → NOT needed          │
│                                     │
│  Saved: ~113 MB                    │
└─────────────────────────────────────┘
```

---

## The Key `pip wheel` Flags in Your Dockerfile

```dockerfile
pip wheel --no-cache-dir --wheel-dir /wheels -r requirements.txt
```

| Flag | Purpose |
|------|---------|
| `--no-cache-dir` | Don't store pip's HTTP cache (saves space in builder) |
| `--wheel-dir /wheels` | Output all `.whl` files to this directory |
| `-r requirements.txt` | Build wheels for all listed packages + their dependencies |

```dockerfile
pip install --no-cache-dir --no-index --find-links=/wheels /wheels/*
```

| Flag | Purpose |
|------|---------|
| `--no-index` | Don't contact PyPI (no internet needed) |
| `--find-links=/wheels` | Look for packages only in this local directory |
| `/wheels/*` | Install all wheel files found |

---

## Summary

| | Without Wheels | With Wheels |
|--|---|---|
| **gcc in final image** | ✅ Required | ❌ Not needed |
| **Internet in Stage 2** | ✅ Required | ❌ Not needed |
| **Build time** | Slow (compiles) | Fast (unzips) |
| **Final image size** | +100–150 MB | Minimal |
| **Security** | Compiler in prod 🚨 | No build tools in prod ✅ |

**TL;DR** — Wheels let you compile in a throwaway builder and ship only the pre-built binaries to production.



About Both Images
# How Both Dockerfiles Work — Complete Walkthrough

---

## Frontend Dockerfile (Flask Template Renderer)

### Architecture

```
┌──────────────────────────────────────────────────────────────────┐
│                        BUILD CONTEXT                              │
│  (files sent to Docker daemon, filtered by .dockerignore)        │
│                                                                  │
│  app.py, requirements.txt, templates/, static/                   │
│  (.git, .venv, tests, Dockerfile, etc. → EXCLUDED)               │
└──────────────────────────┬───────────────────────────────────────┘
                           │
                           ▼
┌──────────────────────────────────────────────────────────────────┐
│  STAGE 1: builder (python:3.12-slim)                             │
│  Purpose: Compile dependencies into wheel files                  │
│  Fate: THROWN AWAY after build                                   │
└──────────────────────────┬───────────────────────────────────────┘
                           │ COPY --from=builder /wheels
                           ▼
┌──────────────────────────────────────────────────────────────────┐
│  STAGE 2: runtime (python:3.12-alpine)                           │
│  Purpose: Run the application                                    │
│  Fate: THIS becomes your final image                             │
└──────────────────────────────────────────────────────────────────┘
```

### Step-by-Step Execution

```dockerfile
# ═══════════════════════════════════════════════
# STAGE 1 — Builder (temporary, discarded later)
# ═══════════════════════════════════════════════

FROM python:3.12-slim AS builder
#    │                    │
#    │                    └── Name this stage "builder" (referenced later)
#    └── Start from Debian slim with Python pre-installed (~130 MB)

WORKDIR /build
#    └── All following commands run inside /build directory

RUN apt-get update && apt-get install -y gcc && rm -rf /var/lib/apt/lists/*
#    │                                    │         │
#    │                                    │         └── Delete apt cache (save space)
#    │                                    └── Install C compiler (needed for C extensions)
#    └── Update package index

COPY requirements.txt .
#    └── Copy ONLY requirements.txt from your machine into /build/
#        (not the whole project — better layer caching)

RUN pip wheel --no-cache-dir --wheel-dir /wheels -r requirements.txt
#    │                           │                    │
#    │                           │                    └── Read package list
#    │                           └── Save all .whl files here
#    └── Download + compile ALL packages into wheel format
#
#    Result: /wheels/ contains ~10-15 .whl files
#    ├── Flask-3.0.3-py3-none-any.whl
#    ├── gunicorn-22.0.0-py3-none-any.whl
#    ├── Jinja2-3.1.4-py3-none-any.whl
#    └── ...
```

```dockerfile
# ═══════════════════════════════════════════════
# STAGE 2 — Runtime (this is your final image)
# ═══════════════════════════════════════════════

FROM python:3.12-alpine AS runtime
#    └── Fresh start! Nothing from Stage 1 exists here unless we COPY it
#        Alpine = ~50 MB (much smaller than Debian slim's ~130 MB)

RUN addgroup -g 1001 -S appgroup && adduser -u 1001 -S -G appgroup appuser
#    └── Create non-root user (security best practice)
#        Container will NOT run as root

WORKDIR /app

COPY --from=builder /wheels /wheels
#    │        │         │       │
#    │        │         │       └── Destination in this stage
#    │        │         └── Source path in builder stage
#    │        └── Reach into the DISCARDED builder stage
#    └── This is the ONLY thing transferred between stages

RUN pip install --no-cache-dir --no-index --find-links=/wheels /wheels/* \
    && rm -rf /wheels
#       │          │               │              │            │
#       │          │               │              │            └── Delete wheels after install
#       │          │               │              └── Install ALL .whl files
#       │          │               └── Look for packages in /wheels/ directory
#       │          └── Don't contact PyPI (offline install)
#       └── Don't cache downloads

COPY app.py .
COPY templates/ templates/
COPY static/ static/
#    └── Copy YOUR application code into the image

ENV PATH="/venv/bin:$PATH" \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PORT=3000
#    └── Set environment variables baked into the image

USER appuser
#    └── Switch from root → appuser (all commands after this run as appuser)

EXPOSE 3000
#    └── Documentation only (tells humans/orchestrators which port)

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:3000/')"
#    └── Docker/K8s periodically checks if the app is alive
#        If it fails 3 times → container marked unhealthy

CMD ["gunicorn", "app:app", "--bind", "0.0.0.0:3000", ...]
#    └── The command that runs when container starts
#        Gunicorn = production WSGI server that runs your Flask app
```

---

## Backend Dockerfile (Flask + Azure SQL)

### Architecture

```
┌──────────────────────────────────────────────────────────────────┐
│                        BUILD CONTEXT                              │
│  app.py, requirements.txt                                        │
└──────────────────────────┬───────────────────────────────────────┘
                           │
                           ▼
┌──────────────────────────────────────────────────────────────────┐
│  STAGE 1: builder (python:3.12-slim)                             │
│  Has: gcc, g++, unixodbc-dev                                     │
│  Does: Compiles pyodbc + Azure SDK into wheels                   │
└──────────────────────────┬───────────────────────────────────────┘
                           │ COPY --from=builder /wheels
                           ▼
┌──────────────────────────────────────────────────────────────────┐
│  STAGE 2: runtime (python:3.12-slim)                             │
│  Has: ODBC Driver 18, unixodbc, libssl3                          │
│  Does: Runs Flask app that talks to Azure SQL                    │
└──────────────────────────────────────────────────────────────────┘
```

### Step-by-Step Execution

```dockerfile
# ═══════════════════════════════════════════════
# STAGE 1 — Builder
# ═══════════════════════════════════════════════

FROM python:3.12-slim AS builder

WORKDIR /build

RUN apt-get update && apt-get install -y --no-install-recommends \
        gcc \          # C compiler
        g++ \          # C++ compiler (pyodbc is C++)
        unixodbc-dev   # ODBC header files (needed to COMPILE pyodbc)
#                        │
#                        └── Headers only! Not needed at runtime.
#                            pyodbc.c includes <sql.h> from this package

COPY requirements.txt .

RUN pip install --upgrade pip \
    && pip wheel --no-cache-dir --wheel-dir /wheels -r requirements.txt
#
#    This compiles:
#    /wheels/
#    ├── pyodbc-5.1.0-cp312-cp312-linux_x86_64.whl     ← compiled C++
#    ├── cryptography-42.0-cp312-cp312-linux_x86_64.whl ← compiled C
#    ├── Flask-3.0.3-py3-none-any.whl                   ← pure Python
#    ├── azure_identity-1.17.1-py3-none-any.whl         ← pure Python
#    └── ... (~30 wheel files total)
```

```dockerfile
# ═══════════════════════════════════════════════
# STAGE 2 — Runtime
# ═══════════════════════════════════════════════

FROM python:3.12-slim AS runtime
#    └── Same base as builder = same glibc = wheels are COMPATIBLE ✅

# ─── Install Microsoft ODBC Driver 18 ───
RUN apt-get update \
    && apt-get install -y curl gnupg2 ca-certificates \
#         │      │          │
#         │      │          └── TLS certificates (needed for Azure SQL)
#         │      └── GPG tool to verify Microsoft's signing key
#         └── Download tool

    && curl -sSL https://packages.microsoft.com/keys/microsoft.asc \
       | gpg --dearmor -o /usr/share/keyrings/microsoft-prod.gpg \
#      └── Download Microsoft's GPG key → convert to binary → save

    && echo "deb [arch=amd64 signed-by=...] \
       https://packages.microsoft.com/debian/12/prod bookworm main" \
       > /etc/apt/sources.list.d/mssql-release.list \
#      └── Add Microsoft's package repository to apt sources

    && apt-get update \
    && ACCEPT_EULA=Y apt-get install -y \
        msodbcsql18 \          # The actual ODBC driver (.so file)
        unixodbc \             # ODBC driver manager (runtime)
        libssl3 \              # TLS library (encrypted connections)
        libgssapi-krb5-2 \     # Kerberos (Azure AD auth)
#
#    What gets installed:
#    /opt/microsoft/msodbcsql18/lib64/libmsodbcsql-18.x.so  ← the driver
#    /usr/lib/x86_64-linux-gnu/libodbc.so                    ← driver manager

    && apt-get remove -y curl gnupg2 \
#      └── Remove tools that were only needed to INSTALL the driver

    && rm -rf /var/lib/apt/lists/*
#      └── Purge apt cache
```

```dockerfile
# ─── Register ODBC Driver ───
RUN DRIVER_SO=$(find /opt/microsoft/msodbcsql18/lib64 -name 'libmsodbcsql-18.*.so.*') \
    && printf '[ODBC Driver 18 for SQL Server]\nDriver=%s\n' "$DRIVER_SO" \
       > /etc/odbcinst.ini
#
#    This creates:
#    /etc/odbcinst.ini:
#    [ODBC Driver 18 for SQL Server]
#    Driver=/opt/microsoft/msodbcsql18/lib64/libmsodbcsql-18.4.so.1.1
#
#    When pyodbc sees DRIVER={ODBC Driver 18 for SQL Server}
#    it reads this file → finds the .so path → loads the driver
```

```dockerfile
# ─── Install Python packages ───
COPY --from=builder /wheels /wheels
RUN pip install --no-cache-dir --no-index --find-links=/wheels /wheels/* \
    && rm -rf /wheels

# ─── Copy app code ───
COPY app.py .

USER appuser
EXPOSE 5000

CMD ["gunicorn", "app:app", "--bind", "0.0.0.0:5000", "--workers", "2", ...]
```

---

## How They Connect at Runtime

```
┌─────────────────────────────────────────────────────────────────────────┐
│                              KUBERNETES / DOCKER                          │
│                                                                          │
│  ┌─────────────────────┐         HTTP          ┌─────────────────────┐  │
│  │   FRONTEND (FE)     │ ───────────────────▶   │    BACKEND (BE)     │  │
│  │                     │    /api/customers       │                     │  │
│  │  Port: 3000         │                        │  Port: 5000         │  │
│  │                     │                        │                     │  │
│  │  Flask + Jinja2     │                        │  Flask + pyodbc     │  │
│  │  Renders HTML pages │                        │  REST API           │  │
│  │  Serves static CSS  │                        │         │           │  │
│  │                     │                        │         │           │  │
│  └─────────────────────┘                        │         ▼           │  │
│                                                 │  ┌─────────────┐    │  │
│                                                 │  │ ODBC Driver │    │  │
│                                                 │  │  Manager    │    │  │
│                                                 │  └──────┬──────┘    │  │
│                                                 │         │           │  │
│                                                 └─────────┼───────────┘  │
│                                                           │ TLS:1433     │
└───────────────────────────────────────────────────────────┼──────────────┘
                                                            │
                                                            ▼
                                                 ┌─────────────────────┐
                                                 │   Azure SQL Server   │
                                                 │   (External)         │
                                                 └─────────────────────┘
```

---

## Request Flow Example: "Save Customer"

```
User clicks "Submit"
       │
       ▼
┌─── FRONTEND CONTAINER ───┐
│ Browser → GET /          │
│ Flask renders HTML        │
│ HTML has JavaScript that  │
│ calls backend API         │
└───────────┬──────────────┘
            │  POST /api/customers
            │  {"firstName": "John", ...}
            ▼
┌─── BACKEND CONTAINER ────┐
│                          │
│  1. Flask receives JSON  │
│  2. Validates fields     │
│  3. get_connection()     │
│     ├── Key Vault → get credentials
│     ├── Build connection string
│     └── pyodbc.connect() │
│         ├── Reads /etc/odbcinst.ini
│         ├── Loads libmsodbcsql-18.so
│         └── TCP:1433 → Azure SQL
│  4. INSERT INTO Customers│
│  5. Return {"success": true}
│                          │
└──────────────────────────┘
```

---

## Connection Chain Inside Backend Container

```
Python code
    │
    │  conn = pyodbc.connect("DRIVER={ODBC Driver 18 for SQL Server};...")
    ▼
pyodbc (Python C++ extension)
    │
    │  Calls SQLDriverConnect()
    ▼
unixODBC Driver Manager (/usr/lib/libodbc.so)
    │
    │  Reads /etc/odbcinst.ini → finds driver path
    ▼
Microsoft ODBC Driver 18 (/opt/microsoft/.../libmsodbcsql-18.so)
    │
    │  Uses libssl3 for TLS encryption
    │  Uses libgssapi-krb5-2 for Azure AD (if configured)
    ▼
TCP connection → Azure SQL Server (port 1433, TLS encrypted)
```

---

## Why Backend MUST Use `slim` (Not Alpine)

```
Frontend                          Backend
────────                          ───────
No C system deps                  Needs: msodbcsql18 (.deb only)
No ODBC driver                    Needs: unixodbc
No TLS libs needed                Needs: libssl3, krb5
Pure Python packages              Needs: glibc (ODBC driver is compiled against it)
    │                                 │
    ▼                                 ▼
Can use Alpine (musl)             MUST use Debian slim (glibc)
Result: 85 MB                     Result: 250 MB
```

---

## Layer Cache Behaviour

```dockerfile
# If requirements.txt HASN'T changed:
COPY requirements.txt .                    ← Cache HIT ✅ (reuses layer)
RUN pip wheel ...                          ← Cache HIT ✅ (skipped entirely)

# If requirements.txt HAS changed:
COPY requirements.txt .                    ← Cache MISS ❌ (file changed)
RUN pip wheel ...                          ← Re-runs (rebuilds all wheels)

# App code changes frequently:
COPY app.py .                              ← Cache MISS ❌ (but cheap — 4KB)
```

This is why `requirements.txt` is copied **before** `app.py` — dependency install is cached until requirements actually change.