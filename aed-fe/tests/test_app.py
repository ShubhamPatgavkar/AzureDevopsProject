"""
Frontend application tests
"""
import pytest
from unittest.mock import patch, MagicMock
import json


def test_home_get(client):
    """Test GET request to home page"""
    response = client.get('/')
    assert response.status_code == 200
    assert b'Customer Form' in response.data


@patch('app.requests.post')
def test_home_post_success(mock_post, client):
    """Test successful customer form submission"""
    # Mock successful backend response
    mock_response = MagicMock()
    mock_response.json.return_value = {
        "success": True,
        "message": "Customer saved successfully"
    }
    mock_response.status_code = 200
    mock_post.return_value = mock_response
    
    form_data = {
        "firstName": "John",
        "lastName": "Doe",
        "mobileNumber": "+1234567890",
        "address": "123 Main St"
    }
    
    response = client.post('/', data=form_data)
    assert response.status_code == 200
    assert b'Customer saved successfully' in response.data
    
    # Verify backend was called
    mock_post.assert_called_once()


@patch('app.requests.post')
def test_home_post_backend_error(mock_post, client):
    """Test form submission when backend is unavailable"""
    # Mock backend connection error
    mock_post.side_effect = Exception("Connection refused")
    
    form_data = {
        "firstName": "John",
        "lastName": "Doe",
        "mobileNumber": "+1234567890",
        "address": "123 Main St"
    }
    
    response = client.post('/', data=form_data)
    assert response.status_code == 200
    assert b'Error connecting to backend' in response.data


@patch('app.requests.post')
def test_home_post_backend_api_error(mock_post, client):
    """Test form submission when backend returns error"""
    # Mock backend API error response
    mock_response = MagicMock()
    mock_response.json.return_value = {
        "success": False,
        "message": "Database error"
    }
    mock_response.status_code = 500
    mock_post.return_value = mock_response
    
    form_data = {
        "firstName": "John",
        "lastName": "Doe",
        "mobileNumber": "+1234567890",
        "address": "123 Main St"
    }
    
    response = client.post('/', data=form_data)
    assert response.status_code == 200
    assert b'Database error' in response.data


def test_backend_url_configuration(app):
    """Test that backend URL is configurable"""
    from app import BACKEND_API_URL
    assert BACKEND_API_URL is not None
    assert 'http' in BACKEND_API_URL.lower()
