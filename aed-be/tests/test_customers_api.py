"""
Customer API endpoint tests
"""
import pytest
from unittest.mock import patch, MagicMock
import json


@patch('app.get_connection')
@patch('app.init_db')
def test_save_customer_success(mock_init_db, mock_get_connection, client, mock_db_connection, sample_customer):
    """Test successful customer creation"""
    mock_conn, mock_cursor = mock_db_connection
    mock_get_connection.return_value = mock_conn
    mock_init_db.return_value = True
    
    response = client.post('/api/customers', 
                          data=json.dumps(sample_customer),
                          content_type='application/json')
    
    assert response.status_code == 201
    data = json.loads(response.data)
    assert data['success'] is True
    assert 'saved successfully' in data['message']
    
    # Verify database operations
    mock_conn.cursor.assert_called()
    mock_cursor.execute.assert_called_once()
    mock_conn.commit.assert_called_once()
    mock_cursor.close.assert_called_once()
    mock_conn.close.assert_called_once()


@patch('app.get_connection')
@patch('app.init_db')
def test_save_customer_missing_first_name(mock_init_db, mock_get_connection, client):
    """Test customer creation without first name"""
    mock_init_db.return_value = True
    
    customer_data = {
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


@patch('app.get_connection')
@patch('app.init_db')
def test_save_customer_missing_last_name(mock_init_db, mock_get_connection, client):
    """Test customer creation without last name"""
    mock_init_db.return_value = True
    
    customer_data = {
        "firstName": "John",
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
def test_save_customer_missing_mobile(mock_init_db, mock_get_connection, client):
    """Test customer creation without mobile number"""
    mock_init_db.return_value = True
    
    customer_data = {
        "firstName": "John",
        "lastName": "Doe",
        "address": "123 Main St"
    }
    
    response = client.post('/api/customers',
                          data=json.dumps(customer_data),
                          content_type='application/json')
    
    assert response.status_code == 400
    data = json.loads(response.data)
    assert data['success'] is False
    assert 'Mobile Number is required' in data['message']


@patch('app.get_connection')
@patch('app.init_db')
def test_save_customer_missing_address(mock_init_db, mock_get_connection, client):
    """Test customer creation without address"""
    mock_init_db.return_value = True
    
    customer_data = {
        "firstName": "John",
        "lastName": "Doe",
        "mobileNumber": "+1234567890"
    }
    
    response = client.post('/api/customers',
                          data=json.dumps(customer_data),
                          content_type='application/json')
    
    assert response.status_code == 400
    data = json.loads(response.data)
    assert data['success'] is False
    assert 'Address is required' in data['message']


@patch('app.get_connection')
@patch('app.init_db')
def test_save_customer_database_error(mock_init_db, mock_get_connection, client, sample_customer):
    """Test customer creation with database error"""
    mock_init_db.return_value = True
    mock_get_connection.side_effect = Exception("Database connection error")
    
    response = client.post('/api/customers',
                          data=json.dumps(sample_customer),
                          content_type='application/json')
    
    assert response.status_code == 500
    data = json.loads(response.data)
    assert data['success'] is False
    assert 'Error saving customer' in data['message']


@patch('app.get_connection')
@patch('app.init_db')
def test_get_customers_success(mock_init_db, mock_get_connection, client, mock_db_connection):
    """Test successful retrieval of customers"""
    mock_conn, mock_cursor = mock_db_connection
    mock_get_connection.return_value = mock_conn
    mock_init_db.return_value = True
    
    # Mock database response
    mock_cursor.description = [
        ('Id',), ('FirstName',), ('LastName',), 
        ('MobileNumber',), ('Address',), ('CreatedAt',)
    ]
    mock_cursor.fetchall.return_value = [
        (1, 'John', 'Doe', '+1234567890', '123 Main St', '2024-01-01'),
        (2, 'Jane', 'Smith', '+0987654321', '456 Oak Ave', '2024-01-02')
    ]
    
    response = client.get('/api/customers')
    
    assert response.status_code == 200
    data = json.loads(response.data)
    assert data['success'] is True
    assert 'customers' in data
    assert len(data['customers']) == 2
    assert data['customers'][0]['FirstName'] == 'John'
    assert data['customers'][1]['FirstName'] == 'Jane'
    
    # Verify SQL query was executed
    mock_cursor.execute.assert_called_once()


@patch('app.get_connection')
@patch('app.init_db')
def test_get_customers_empty_list(mock_init_db, mock_get_connection, client, mock_db_connection):
    """Test retrieval when no customers exist"""
    mock_conn, mock_cursor = mock_db_connection
    mock_get_connection.return_value = mock_conn
    mock_init_db.return_value = True
    
    mock_cursor.description = [('Id',), ('FirstName',), ('LastName',), ('MobileNumber',), ('Address',)]
    mock_cursor.fetchall.return_value = []
    
    response = client.get('/api/customers')
    
    assert response.status_code == 200
    data = json.loads(response.data)
    assert data['success'] is True
    assert data['customers'] == []


@patch('app.get_connection')
@patch('app.init_db')
def test_get_customers_database_error(mock_init_db, mock_get_connection, client):
    """Test customer retrieval with database error"""
    mock_init_db.return_value = True
    mock_get_connection.side_effect = Exception("Database query error")
    
    response = client.get('/api/customers')
    
    assert response.status_code == 500
    data = json.loads(response.data)
    assert data['success'] is False
    assert 'Error retrieving customers' in data['message']


@patch('app.get_connection')
@patch('app.init_db')
def test_save_customer_invalid_json(mock_init_db, mock_get_connection, client):
    """Test customer creation with invalid JSON"""
    mock_init_db.return_value = True
    
    response = client.post('/api/customers',
                          data='invalid json',
                          content_type='application/json')
    
    # Should handle invalid JSON gracefully
    assert response.status_code in [400, 415, 500]
