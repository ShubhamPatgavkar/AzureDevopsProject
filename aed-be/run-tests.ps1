
# Run Tests Script
# Quick test runner for backend tests (Windows)

Write-Host "=================================================="
Write-Host "Backend Test Suite Runner"
Write-Host "=================================================="
Write-Host ""

# Check if virtual environment exists
if (!(Test-Path "venv")) {
    Write-Host "Virtual environment not found. Creating..." -ForegroundColor Yellow
    python -m venv venv
}

# Activate virtual environment
Write-Host "Activating virtual environment..." -ForegroundColor Green
& .\venv\Scripts\Activate.ps1

# Install dependencies
Write-Host "Installing dependencies..." -ForegroundColor Green
pip install -q -r requirements-dev.txt

Write-Host ""
Write-Host "=================================================="
Write-Host "Running Test Suite (26 test cases)"
Write-Host "=================================================="
Write-Host ""

# Run tests with coverage
pytest tests/ `
    --cov=. `
    --cov-report=html `
    --cov-report=term-missing `
    -v

Write-Host ""
Write-Host "=================================================="
Write-Host "Tests Complete!" -ForegroundColor Green
Write-Host "=================================================="
Write-Host ""
Write-Host "Coverage report: htmlcov/index.html"
Write-Host ""
