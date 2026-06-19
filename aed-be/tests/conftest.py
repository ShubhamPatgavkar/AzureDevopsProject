"""
Pytest configuration and fixtures
"""
import pytest
import os
from unittest.mock import Mock, MagicMock, patch


@pytest.fixture
def app():
    """Create Flask app for testing"""
    # Set test environment variables before importing app
    os.environ['DB_SERVER'] = 'test-server.database.windows.net'
    os.environ['DB_DATABASE'] = 'test_db'
    os.environ['KEY_VAULT_URL'] = 'https://test-vault.vault.azure.net/'
    os.environ['DB_DRIVER'] = 'ODBC Driver 18 for SQL Server'
    
    # Mock Azure components before importing app
    with patch('app.DefaultAzureCredential'), \
         patch('app.SecretClient'):
        from app import app as flask_app
        flask_app.config['TESTING'] = True
        yield flask_app


@pytest.fixture
def client(app):
    """Create test client"""
    return app.test_client()


@pytest.fixture
def mock_db_connection():
    """Mock database connection"""
    mock_conn = MagicMock()
    mock_cursor = MagicMock()
    mock_conn.cursor.return_value = mock_cursor
    return mock_conn, mock_cursor


@pytest.fixture
def sample_customer():
    """Sample customer data for testing"""
    return {
        "firstName": "John",
        "lastName": "Doe",
        "mobileNumber": "+1234567890",
        "address": "123 Main St, City, State 12345"
    }
