# Frontend Tests

This directory contains unit tests for the frontend application.

## Test Structure

```
tests/
├── __init__.py          # Test package initialization
├── conftest.py          # Pytest fixtures and configuration
└── test_app.py          # Application tests
```

## Running Tests

### Run all tests
```bash
pytest tests/ -v
```

### Run with coverage
```bash
pytest tests/ --cov=. --cov-report=html --cov-report=term -v
```

### Run specific test
```bash
pytest tests/test_app.py::test_home_get -v
```

## Test Coverage

- ✅ `test_home_get` - GET request to home page
- ✅ `test_home_post_success` - Successful form submission
- ✅ `test_home_post_backend_error` - Backend connection error handling
- ✅ `test_home_post_backend_api_error` - Backend API error response
- ✅ `test_backend_url_configuration` - Backend URL configuration

**Total: 5 test cases**

## Mocking Strategy

The tests mock the `requests.post` call to the backend API to avoid external dependencies:

```python
@patch('app.requests.post')
def test_home_post_success(mock_post, client):
    mock_response = MagicMock()
    mock_response.json.return_value = {"success": True, "message": "..."}
    mock_post.return_value = mock_response
```

## Integration with Pipeline

Tests run automatically in the **Test** stage of the development pipeline:

```yaml
- stage: Test
  jobs:
  - job: PyTest
    steps:
      - script: pytest tests/ --cov=. -v
```

## Adding New Tests

1. Create test file: `tests/test_<feature>.py`
2. Import fixtures from `conftest.py`
3. Use `client` fixture for HTTP requests
4. Mock external dependencies

Example:
```python
def test_new_feature(client):
    response = client.get('/new-route')
    assert response.status_code == 200
```
