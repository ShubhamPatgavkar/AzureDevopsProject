"""
Pytest configuration and fixtures
"""
import pytest
import os
from unittest.mock import Mock, patch


@pytest.fixture
def app():
    """Create Flask app for testing"""
    os.environ['BACKEND_API_URL'] = 'http://test-backend:5000'
    
    from app import app as flask_app
    flask_app.config['TESTING'] = True
    flask_app.config['WTF_CSRF_ENABLED'] = False
    yield flask_app


@pytest.fixture
def client(app):
    """Create test client"""
    return app.test_client()
