#!/bin/bash

# Run Tests Script
# Quick test runner for backend tests

set -e

echo "=================================================="
echo "Backend Test Suite Runner"
echo "=================================================="
echo ""

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if virtual environment exists
if [ ! -d "venv" ]; then
    echo -e "${YELLOW}Virtual environment not found. Creating...${NC}"
    python3 -m venv venv
fi

# Activate virtual environment
echo -e "${GREEN}Activating virtual environment...${NC}"
source venv/bin/activate

# Install dependencies
echo -e "${GREEN}Installing dependencies...${NC}"
pip install -q -r requirements-dev.txt

echo ""
echo "=================================================="
echo "Running Test Suite (26 test cases)"
echo "=================================================="
echo ""

# Run tests with coverage
pytest tests/ \
    --cov=. \
    --cov-report=html \
    --cov-report=term-missing \
    -v

echo ""
echo "=================================================="
echo -e "${GREEN}Tests Complete!${NC}"
echo "=================================================="
echo ""
echo "Coverage report: htmlcov/index.html"
echo ""
