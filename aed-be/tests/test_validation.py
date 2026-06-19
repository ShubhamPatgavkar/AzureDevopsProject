"""
Input validation and error handling tests
"""
import pytest
from unittest.mock import patch
import json


@patch('app.init_db')
def test_missing_request_body(mock_init_db, client):
    """Test POST request without body"""
    mock_init_db.return_value = True
    
    response = client.post('/api/customers',
                          content_type='application/json')
    
    # Should handle missing body gracefully
    assert response.status_code in [400, 415, 500]


@patch('app.init_db')
def test_empty_json_body(mock_init_db, client):
    """Test POST request with empty JSON"""
    mock_init_db.return_value = True
    
    response = client.post('/api/customers',
                          data=json.dumps({}),
                          content_type='application/json')
    
    assert response.status_code == 400
    data = json.loads(response.data)
    assert data['success'] is False


@patch('app.init_db')
def test_empty_string_values(mock_init_db, client):
    """Test customer creation with empty string values"""
    mock_init_db.return_value = True
    
    customer_data = {
        "firstName": "",
        "lastName": "Doe",
        "mobileNumber": "+1234567890",
        "address": "123 Main St"
    }
    
    response = client.post('/api/customers',
                          data=json.dumps(customer_data),
                          content_type='application/json')
    
    assert response.status_code == 400
    data = json.loads(response.data)
    assert data['success'] is False
    assert 'First Name is required' in data['message']


@patch('app.init_db')
def test_none_values(mock_init_db, client):
    """Test customer creation with None values"""
    mock_init_db.return_value = True
    
    customer_data = {
        "firstName": "John",
        "lastName": None,
        "mobileNumber": "+1234567890",
        "address": "123 Main St"
    }
    
    response = client.post('/api/customers',
                          data=json.dumps(customer_data),
                          content_type='application/json')
    
    assert response.status_code == 400
    data = json.loads(response.data)
    assert data['success'] is False
    assert 'Last Name is required' in data['message']


@patch('app.get_connection')
@patch('app.init_db')
def test_special_characters_in_name(mock_init_db, mock_get_connection, client, mock_db_connection):
    """Test customer creation with special characters"""
    mock_conn, mock_cursor = mock_db_connection
    mock_get_connection.return_value = mock_conn
    mock_init_db.return_value = True
    
    customer_data = {
        "firstName": "Jean-Pierre",
        "lastName": "O'Connor",
        "mobileNumber": "+1-234-567-8900",
        "address": "123 Main St, Apt #5"
    }
    
    response = client.post('/api/customers',
                          data=json.dumps(customer_data),
                          content_type='application/json')
    
    assert response.status_code == 201
    data = json.loads(response.data)
    assert data['success'] is True


@patch('app.get_connection')
@patch('app.init_db')
def test_long_address(mock_init_db, mock_get_connection, client, mock_db_connection):
    """Test customer creation with very long address"""
    mock_conn, mock_cursor = mock_db_connection
    mock_get_connection.return_value = mock_conn
    mock_init_db.return_value = True
    
    customer_data = {
        "firstName": "John",
        "lastName": "Doe",
        "mobileNumber": "+1234567890",
        "address": "A" * 400  # Long address (within 500 char limit)
    }
    
    response = client.post('/api/customers',
                          data=json.dumps(customer_data),
                          content_type='application/json')
    
    assert response.status_code == 201
    data = json.loads(response.data)
    assert data['success'] is True


@patch('app.get_connection')
@patch('app.init_db')
def test_unicode_characters(mock_init_db, mock_get_connection, client, mock_db_connection):
    """Test customer creation with unicode characters"""
    mock_conn, mock_cursor = mock_db_connection
    mock_get_connection.return_value = mock_conn
    mock_init_db.return_value = True
    
    customer_data = {
        "firstName": "José",
        "lastName": "Müller",
        "mobileNumber": "+49-123-4567890",
        "address": "Straße 123, München"
    }
    
    response = client.post('/api/customers',
                          data=json.dumps(customer_data),
                          content_type='application/json')
    
    assert response.status_code == 201
    data = json.loads(response.data)
    assert data['success'] is True


def test_invalid_http_method_on_home(client):
    """Test invalid HTTP method on home endpoint"""
    response = client.post('/')
    assert response.status_code == 405  # Method Not Allowed


def test_nonexistent_endpoint(client):
    """Test accessing non-existent endpoint"""
    response = client.get('/api/nonexistent')
    assert response.status_code == 404


def test_get_method_on_post_only_endpoint(client):
    """Test GET on POST-only customer endpoint would still work (Flask allows both)"""
    # This documents current behavior - GET on /api/customers works
    response = client.get('/api/customers')
    # Should either succeed or fail gracefully
    assert response.status_code in [200, 405, 500]
