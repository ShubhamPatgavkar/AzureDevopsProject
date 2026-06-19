# ─────────────────────────────────────────────
# Stage 1 – dependency builder
# ─────────────────────────────────────────────
FROM python:3.12-slim AS builder

WORKDIR /build

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        gcc \
        g++ \
        unixodbc-dev \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .

RUN pip install --upgrade pip \
    && pip wheel --no-cache-dir --wheel-dir /wheels -r requirements.txt


# ─────────────────────────────────────────────
# Stage 2 – runtime image
# ─────────────────────────────────────────────
FROM python:3.12-slim AS runtime

LABEL org.opencontainers.image.title="AED Backend API" \
      org.opencontainers.image.description="Flask + pyodbc backend for Azure SQL" \
      org.opencontainers.image.base.name="python:3.12-slim"

# Step 1: Install system dependencies and ODBC driver
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        curl \
        gnupg2 \
        apt-transport-https \
        ca-certificates \
        unixodbc \
        unixodbc-dev \
        libssl3 \
        libgssapi-krb5-2 \
    && curl -sSL https://packages.microsoft.com/keys/microsoft.asc \
       | gpg --dearmor -o /usr/share/keyrings/microsoft-prod.gpg \
    && echo "deb [arch=amd64 signed-by=/usr/share/keyrings/microsoft-prod.gpg] \
       https://packages.microsoft.com/debian/12/prod bookworm main" \
       > /etc/apt/sources.list.d/mssql-release.list \
    && apt-get update \
    && ACCEPT_EULA=Y apt-get install -y --no-install-recommends \
        msodbcsql18 \
    && apt-get autoremove -y curl gnupg2 \
    && rm -rf /var/lib/apt/lists/*

# Step 2: Verify ODBC driver installation
RUN ls -la /opt/microsoft/msodbcsql18/lib64/ || echo "Driver directory not found"

# Step 3: Create proper ODBC driver entry in odbcinst.ini
# Use dynamic lookup so the exact versioned .so name (e.g. libmsodbcsql-18.6.so.2.1) is always correct
RUN DRIVER_SO=$(ls /opt/microsoft/msodbcsql18/lib64/libmsodbcsql-18.*.so.* | head -1) \
    && echo "[ODBC Driver 18 for SQL Server]" > /etc/odbcinst.ini \
    && echo "Description=Microsoft ODBC Driver 18 for SQL Server" >> /etc/odbcinst.ini \
    && echo "Driver=${DRIVER_SO}" >> /etc/odbcinst.ini \
    && echo "UsageCount=1" >> /etc/odbcinst.ini \
    && cat /etc/odbcinst.ini

# Step 4: Test ODBC driver registration
RUN odbcinst -j

# Step 5: Create non-root user
RUN groupadd --gid 1001 appgroup \
    && useradd --uid 1001 --gid appgroup --no-create-home appuser

# Step 6: Setup Python wheels
WORKDIR /app

COPY --from=builder /wheels /wheels
RUN pip install --no-cache-dir --no-index --find-links=/wheels /wheels/* \
    && rm -rf /wheels

# Step 7: Copy application
COPY app.py .

# Step 8: Set user and environment
USER appuser

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PORT=5000

EXPOSE 5000

HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=5 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:5000/')" \
    || exit 1

CMD ["gunicorn", "app:app", \
     "--bind", "0.0.0.0:5000", \
     "--workers", "2", \
     "--worker-class", "sync", \
     "--timeout", "120", \
     "--graceful-timeout", "60", \
     "--access-logfile", "-", \
     "--error-logfile", "-", \
     "--log-level", "info"]