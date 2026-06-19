# ─────────────────────────────────────────────
# Stage 1 – dependency builder (Alpine, musl)
# ─────────────────────────────────────────────
FROM python:3.12.13-alpine AS builder

WORKDIR /build

# Only needed if any dependency has C extensions
RUN apk add --no-cache \
        gcc \
        musl-dev \
        libffi-dev

COPY requirements.txt .

# Build all wheels — compatible with the runtime's musl libc
RUN pip wheel --no-cache-dir --wheel-dir /wheels -r requirements.txt


# ─────────────────────────────────────────────
# Stage 2 – runtime image (same Alpine base)
# ─────────────────────────────────────────────
FROM python:3.12.13-alpine AS runtime

ARG BUILD_DATE
ARG GIT_COMMIT

LABEL org.opencontainers.image.title="AED Frontend" \
      org.opencontainers.image.description="Flask template-rendering frontend" \
      org.opencontainers.image.base.name="python:3.12.13-alpine" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.revision="${GIT_COMMIT}"

# Alpine-compatible user creation
RUN addgroup -g 1001 -S appgroup \
    && adduser -u 1001 -S -G appgroup -H -s /sbin/nologin appuser

WORKDIR /app

# Install dependencies directly into system Python — no venv overhead
COPY --from=builder /wheels /wheels
RUN pip install --no-cache-dir --no-compile --no-index --find-links=/wheels /wheels/* \
    && rm -rf /wheels \
    && find /usr/local/lib/python3.12 -type d -name "__pycache__" -exec rm -rf {} + 2>/dev/null; true \
    && find /usr/local/lib/python3.12 -type d -name "*.dist-info" -exec sh -c \
       'for d; do find "$d" ! -name METADATA ! -name RECORD ! -name top_level.txt ! -name INSTALLER -type f -delete; done' _ {} + \
    && find /usr/local/lib/python3.12 -type d \( -name "tests" -o -name "test" \) -exec rm -rf {} + 2>/dev/null; true

# Copy application code
COPY app.py .
COPY templates/ templates/
COPY static/ static/

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PYTHONFAULTHANDLER=1 \
    PYTHONHASHSEED=random \
    GUNICORN_WORKERS=3 \
    GUNICORN_THREADS=2 \
    GUNICORN_TIMEOUT=60 \
    GUNICORN_KEEPALIVE=5 \
    PORT=3000

USER appuser

EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:3000/')" \
    || exit 1

CMD ["sh", "-c", \
     "gunicorn app:app \
      --bind 0.0.0.0:${PORT} \
      --workers ${GUNICORN_WORKERS} \
      --threads ${GUNICORN_THREADS} \
      --worker-class sync \
      --timeout ${GUNICORN_TIMEOUT} \
      --keep-alive ${GUNICORN_KEEPALIVE} \
      --preload \
      --forwarded-allow-ips='*' \
      --access-logfile - \
      --error-logfile - \
      --log-level info"]