# AED Backend API

Flask-based REST API backend service for the AED application with Azure SQL Database integration.

## Prerequisites

- Python 3.12+
- Azure SQL Database
- ODBC Driver for SQL Server

## Getting Started

1. **Install dependencies:**
   ```bash
   pip install -r requirements.txt
   ```

2. **Configure environment variables:**
   Create a `.env` file with:
   ```
   DB_SERVER=<your-server>.database.windows.net
   DB_DATABASE=<database-name>
   DB_USERNAME=<username>
   DB_PASSWORD=<password>
   DB_DRIVER={ODBC Driver 18 for SQL Server}
   ```

3. **Run locally:**
   ```bash
   python app.py
   ```
   API will be available at `http://localhost:5000`

## Docker

```bash
# Build
docker build -t aed-backend .

# Run
docker run -p 5000:5000 --env-file .env aed-backend
```

## Testing

The backend includes a comprehensive test suite with 26 test cases covering all API endpoints.

### Quick Start
```bash
# Install test dependencies
pip install -r requirements-dev.txt

# Run all tests
pytest tests/ -v

# Run with coverage
pytest tests/ --cov=. --cov-report=html --cov-report=term -v
```

### Test Categories
- **Health Tests** (5 tests): `/` and `/health/db` endpoints
- **Customer API Tests** (11 tests): CRUD operations and error handling
- **Validation Tests** (10 tests): Input validation and edge cases

### Coverage
- ~85% code coverage with unit tests
- All critical paths covered (API endpoints, validation, error handling)

### Pipeline Integration
Tests run automatically in the Dev CI pipeline:
- Executes on every commit to dev/develop/feature branches
- Publishes test results to Azure DevOps Test Plans
- Generates coverage reports
- Fails build if tests fail

See [tests/TEST-GUIDE.md](tests/TEST-GUIDE.md) for detailed testing documentation.

## Deployment

Deployed to Azure using Kubernetes (AKS). See [aed-Helm](../aed-Helm) for deployment configurations.

## Tech Stack

- Flask 3.0
- PyODBC
- Gunicorn
- Azure Identity & Key Vault