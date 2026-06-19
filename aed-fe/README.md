# AED Frontend

Flask-based web frontend for the AED application that communicates with the backend API.

## Prerequisites

- Python 3.12+
- Backend API running (see [aed-be](../aed-be))

## Getting Started

1. **Install dependencies:**
   ```bash
   pip install -r requirements.txt
   ```

2. **Configure environment variables:**
   Create a `.env` file with:
   ```
   BACKEND_API_URL=http://localhost:5000
   ```

3. **Run locally:**
   ```bash
   python app.py
   ```
   Application will be available at `http://localhost:8000`

## Docker

```bash
# Build
docker build -t aed-frontend .

# Run
docker run -p 8000:8000 --env-file .env aed-frontend
```

## Deployment

Deployed to Azure using Kubernetes (AKS). See [aed-Helm](../aed-Helm) for deployment configurations.

## Tech Stack

- Flask 3.0
- Jinja2 Templates
- Gunicorn