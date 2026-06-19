# Backend Test Suite

Comprehensive test coverage for the backend Flask API.

## Test Summary

| Test File | Focus | Test Count |
|-----------|-------|-----------|
| `test_health.py` | Health check endpoints | 5 tests |
| `test_customers_api.py` | Customer CRUD operations | 11 tests |
| `test_validation.py` | Input validation & errors | 10 tests |

**Total: 26 test cases**

## Test Coverage

### Health Endpoints (`test_health.py`)
- ✅ `test_home_endpoint` - Basic health check returns success
- ✅ `test_home_endpoint_returns_json` - Verifies JSON response format
- ✅ `test_db_health_success` - Database connectivity check succeeds
- ✅ `test_db_health_failure` - Database connection error handling
- ✅ `test_db_health_query_failure` - Database query error handling

### Customer API (`test_customers_api.py`)
- ✅ `test_save_customer_success` - Create customer with valid data
- ✅ `test_save_customer_missing_first_name` - Validation: firstName required
- ✅ `test_save_customer_missing_last_name` - Validation: lastName required
- ✅ `test_save_customer_missing_mobile` - Validation: mobileNumber required
- ✅ `test_save_customer_missing_address` - Validation: address required
- ✅ `test_save_customer_database_error` - Database error handling on save
- ✅ `test_get_customers_success` - Retrieve customer list
- ✅ `test_get_customers_empty_list` - Handle empty customer table
- ✅ `test_get_customers_database_error` - Database error handling on retrieval
- ✅ `test_save_customer_invalid_json` - Invalid JSON format handling

### Input Validation (`test_validation.py`)
- ✅ `test_missing_request_body` - Handle missing request body
- ✅ `test_empty_json_body` - Handle empty JSON object
- ✅ `test_empty_string_values` - Reject empty string fields
- ✅ `test_none_values` - Reject None/null values
- ✅ `test_special_characters_in_name` - Accept special chars (hyphens, apostrophes)
- ✅ `test_long_address` - Accept long addresses (400 chars)
- ✅ `test_unicode_characters` - Accept unicode/international characters
- ✅ `test_invalid_http_method_on_home` - Method not allowed handling
- ✅ `test_nonexistent_endpoint` - 404 handling
- ✅ `test_get_method_on_post_only_endpoint` - HTTP method validation

## Running Tests Locally

### Setup
```bash
# Install test dependencies
pip install -r requirements-dev.txt
```

### Run All Tests
```bash
pytest tests/ -v
```

### Run with Coverage
```bash
pytest tests/ --cov=. --cov-report=html --cov-report=term -v
```

Output:
```
tests/test_health.py::test_home_endpoint PASSED
tests/test_health.py::test_db_health_success PASSED
tests/test_customers_api.py::test_save_customer_success PASSED
...
Coverage: 85%
```

### Run Specific Test Categories
```bash
# Health tests only
pytest tests/test_health.py -v

# API tests only
pytest tests/test_customers_api.py -v

# Validation tests only
pytest tests/test_validation.py -v
```

### Run Single Test
```bash
pytest tests/test_health.py::test_home_endpoint -v
```

## Pipeline Integration

These tests run automatically in the **Test** stage of [dev-backend-pipeline.yml](../pipelines/dev-backend-pipeline.yml):

```yaml
- stage: Test
  jobs:
  - template: templates/stages/test.yml
    parameters:
      pythonVersion: '3.11'
```

The pipeline:
1. Installs pytest and pytest-cov
2. Creates tests/ directory if missing
3. Runs all tests with coverage
4. Publishes test results to Azure DevOps
5. Publishes coverage reports

### Pipeline Test Output
- **Test Results**: Published to Azure DevOps Test Plans
- **Coverage Report**: Available as pipeline artifact
- **JUnit XML**: `test-results.xml` for dashboard integration
- **Coverage XML**: `coverage.xml` for code coverage tracking

## Mocking Strategy

The tests use extensive mocking to avoid external dependencies:

### Azure Key Vault
```python
@patch('app.DefaultAzureCredential')
@patch('app.SecretClient')
```

### SQL Database
```python
@patch('app.get_connection')
def test_save_customer(mock_get_connection, ...):
    mock_conn = MagicMock()
    mock_cursor = MagicMock()
    mock_get_connection.return_value = mock_conn
```

### Database Initialization
```python
@patch('app.init_db')
def test_api_endpoint(mock_init_db, ...):
    mock_init_db.return_value = True
```

## Fixtures

Shared fixtures defined in `conftest.py`:

- **`app`**: Flask test application with mocked Azure services
- **`client`**: Flask test client for making requests
- **`mock_db_connection`**: Mock database connection and cursor
- **`sample_customer`**: Sample customer data for testing

## Test Patterns

### Success Case
```python
@patch('app.get_connection')
def test_save_customer_success(mock_get_connection, client, sample_customer):
    response = client.post('/api/customers', json=sample_customer)
    assert response.status_code == 200
    assert response.json['success'] is True
```

### Validation Error
```python
def test_save_customer_missing_field(client):
    response = client.post('/api/customers', json={...})
    assert response.status_code == 400
    assert 'required' in response.json['message']
```

### Error Handling
```python
@patch('app.get_connection')
def test_database_error(mock_get_connection, client):
    mock_get_connection.side_effect = Exception("DB Error")
    response = client.post('/api/customers', json={...})
    assert response.status_code == 500
```

## Next Steps

### Potential Enhancements
1. **Integration Tests**: Test with real database (testcontainers)
2. **Load Tests**: Performance testing with locust
3. **Security Tests**: Input sanitization, SQL injection
4. **E2E Tests**: Full workflow testing
5. **Contract Tests**: API contract validation

### Coverage Goals
- **Current**: ~85% (mocked unit tests)
- **Target**: 90%+ with integration tests
- **Critical Paths**: All API endpoints 100% covered

## Troubleshooting

### Import Errors
If you see import errors, ensure the parent directory is in PYTHONPATH:
```python
# tests/__init__.py adds parent dir automatically
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), '..')))
```

### Mock Not Working
Ensure patches match the import location:
```python
# If app.py does: from azure.identity import DefaultAzureCredential
# Then patch: @patch('app.DefaultAzureCredential')
```

### Tests Pass Locally But Fail in Pipeline
- Check Python version matches (3.11)
- Verify all dependencies in requirements-dev.txt
- Check environment variables in pipeline

## References

- [Pytest Documentation](https://docs.pytest.org/)
- [Flask Testing](https://flask.palletsprojects.com/en/3.0.x/testing/)
- [unittest.mock](https://docs.python.org/3/library/unittest.mock.html)
