"""
Health endpoint tests
"""
import pytest
from unittest.mock import patch, MagicMock
import json


def test_home_endpoint(client):
    """Test basic health check endpoint"""
    response = client.get('/')
    assert response.status_code == 200
    
    data = json.loads(response.data)
    assert data['success'] is True
    assert 'message' in data
    assert data['message'] == 'Backend API Running'
    assert 'database' in data


def test_home_endpoint_returns_json(client):
    """Test that home endpoint returns JSON"""
    response = client.get('/')
    assert response.content_type == 'application/json'


@patch('app.get_connection')
@patch('app.init_db')
def test_db_health_success(mock_init_db, mock_get_connection, client, mock_db_connection):
    """Test database health check with successful connection"""
    mock_conn, mock_cursor = mock_db_connection
    mock_cursor.fetchone.return_value = (1,)
    mock_get_connection.return_value = mock_conn
    mock_init_db.return_value = True
    
    response = client.get('/health/db')
    assert response.status_code == 200
    
    data = json.loads(response.data)
    assert data['success'] is True
    assert data['message'] == 'Database connection successful'
    assert data['result'] == 1
    
    # Verify connection methods were called
    mock_conn.cursor.assert_called_once()
    mock_cursor.execute.assert_called_once_with("SELECT 1")
    mock_cursor.fetchone.assert_called_once()
    mock_cursor.close.assert_called_once()
    mock_conn.close.assert_called_once()


@patch('app.init_db')
@patch('app.get_connection')
def test_db_health_failure(mock_get_connection, mock_init_db, client):
    """Test database health check with connection failure"""
    mock_init_db.return_value = True
    mock_get_connection.side_effect = Exception("Connection failed")
    
    response = client.get('/health/db')
    assert response.status_code == 503
    
    data = json.loads(response.data)
    assert data['success'] is False
    assert 'Database connection failed' in data['message']


@patch('app.init_db')
@patch('app.get_connection')
def test_db_health_query_failure(mock_get_connection, mock_init_db, client, mock_db_connection):
    """Test database health check with query execution failure"""
    mock_conn, mock_cursor = mock_db_connection
    mock_cursor.execute.side_effect = Exception("Query execution failed")
    mock_get_connection.return_value = mock_conn
    mock_init_db.return_value = True
    
    response = client.get('/health/db')
    assert response.status_code == 503
    
    data = json.loads(response.data)
    assert data['success'] is False
    assert 'failed' in data['message'].lower()
