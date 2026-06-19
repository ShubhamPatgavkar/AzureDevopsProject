
---

## 2. **Event-Driven Refresh (Recommended for Production)**
Azure Key Vault can emit events (via [Event Grid](https://learn.microsoft.com/en-us/azure/key-vault/secrets/event-grid-overview)) when a secret changes. Your app can listen for these events and refresh the cache immediately.

### **How to Implement:**

1. **Set up an Azure Event Grid subscription** for Key Vault secret change events.
2. **Create a webhook endpoint** in your app (e.g., `/keyvault/refresh`) to receive events.
3. **When an event is received**, invalidate or refresh the cached secret.

#### **Example Flow:**
- Key Vault secret is rotated.
- Event Grid sends a POST request to your app’s webhook.
- Your app clears the cache for that secret.
- Next DB connection fetches the new secret.

#### **Sample Webhook Handler (Flask):**
```python
@app.route("/keyvault/refresh", methods=["POST"])
def keyvault_refresh():
    event = request.json
    secret_name = event['data']['objectName']  # Parse as per Event Grid schema
    with _cache_lock:
        if secret_name in _secret_cache:
            del _secret_cache[secret_name]
    return jsonify({"success": True})
```

- **Pros:** Near-instant update after rotation.
- **Cons:** Requires Azure setup and public endpoint or relay.

---

## **Which Should You Use?**
- **For most apps:** Start with periodic refresh (simple, reliable).
- **For high-security/enterprise:** Combine both for best results (polling as fallback, event-driven for instant updates).

---

## **References**
- [Azure Key Vault Event Grid Integration](https://learn.microsoft.com/en-us/azure/key-vault/secrets/event-grid-overview)
- [Key Vault Secret Caching Best Practices](https://learn.microsoft.com/en-us/azure/key-vault/secrets/secrets-best-practices#cache-secrets)

---


Current Setup 

- Caches secrets in memory.
- Refreshes secrets when an Event Grid webhook is triggered (i.e., when Key Vault rotates a secret).
- Falls back to periodic refresh and on authentication failure for resilience.
  -  perform force refresh to get the new credentials (backup if event driven is not working)



Code Change

``` python

from flask import Flask, request, jsonify
from flask_cors import CORS
from dotenv import load_dotenv
import pyodbc
import logging
import os
import threading
import time
from azure.identity import DefaultAzureCredential
from azure.keyvault.secrets import SecretClient

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")

# Load Environment Variables
load_dotenv()

app = Flask(__name__)
CORS(app)

KEY_VAULT_URL = os.getenv("KEY_VAULT_URL")
credential = DefaultAzureCredential()
secret_client = SecretClient(vault_url=KEY_VAULT_URL, credential=credential) if KEY_VAULT_URL else None

DB_SERVER = os.getenv("DB_SERVER")
DB_DATABASE = os.getenv("DB_DATABASE")
DB_DRIVER = os.getenv("DB_DRIVER", "ODBC Driver 18 for SQL Server")
DB_TRUST_CERT = os.getenv("DB_TRUST_CERT", "no")
HOST = os.getenv("HOST", "0.0.0.0")
PORT = int(os.getenv("PORT", 5000))

# Secret cache and lock
_secret_cache = {}
_cache_lock = threading.Lock()
CACHE_TTL_SECONDS = 600  # 10 minutes

def get_secret_from_keyvault(secret_name):
    """Get secret from Azure Key Vault with caching and periodic refresh."""
    global _secret_cache
    now = time.time()
    with _cache_lock:
        cache_entry = _secret_cache.get(secret_name)
        if cache_entry and now - cache_entry['timestamp'] < CACHE_TTL_SECONDS:
            return cache_entry['value']
        # Fetch from Key Vault
        if secret_client:
            secret = secret_client.get_secret(secret_name).value
            _secret_cache[secret_name] = {'value': secret, 'timestamp': now}
            return secret
        else:
            return os.getenv(secret_name.upper().replace('-', '_'))

def refresh_secret(secret_name):
    """Force refresh secret from Key Vault (used by webhook)."""
    global _secret_cache
    with _cache_lock:
        if secret_client:
            secret = secret_client.get_secret(secret_name).value
            _secret_cache[secret_name] = {'value': secret, 'timestamp': time.time()}
            logging.info(f"Secret '{secret_name}' refreshed from Key Vault.")
        else:
            _secret_cache[secret_name] = {'value': os.getenv(secret_name.upper().replace('-', '_')), 'timestamp': time.time()}

def get_connection():
    """Get database connection, refresh secret on authentication failure."""
    try:
        db_username = get_secret_from_keyvault("sql-admin-username")
        db_password = get_secret_from_keyvault("sql-admin-password")
        if not db_username or not db_password:
            raise Exception("Database credentials not found in Key Vault or environment variables")
        connection_string = (
            f"DRIVER={{{DB_DRIVER}}};"
            f"SERVER={DB_SERVER};"
            f"DATABASE={DB_DATABASE};"
            f"UID={db_username};"
            f"PWD={db_password};"
            f"Encrypt=yes;"
            f"TrustServerCertificate={DB_TRUST_CERT};"
            f"Connection Timeout=30;"
        )
        logging.info(f"Connecting to database server: {DB_SERVER}")
        try:
            return pyodbc.connect(connection_string)
        except pyodbc.Error as e:
            # If authentication fails, force refresh and retry once
            logging.warning("DB authentication failed, refreshing secrets and retrying...")
            refresh_secret("sql-admin-username")
            refresh_secret("sql-admin-password")
            db_username = get_secret_from_keyvault("sql-admin-username")
            db_password = get_secret_from_keyvault("sql-admin-password")
            connection_string = (
                f"DRIVER={{{DB_DRIVER}}};"
                f"SERVER={DB_SERVER};"
                f"DATABASE={DB_DATABASE};"
                f"UID={db_username};"
                f"PWD={db_password};"
                f"Encrypt=yes;"
                f"TrustServerCertificate={DB_TRUST_CERT};"
                f"Connection Timeout=30;"
            )
            return pyodbc.connect(connection_string)
    except Exception as e:
        logging.error(f"Database connection error: {str(e)}")
        raise

_db_initialized = False

def init_db():
    """Create the Customers table if it doesn't exist."""
    global _db_initialized
    if _db_initialized:
        return True
    create_table_sql = """
    IF NOT EXISTS (
        SELECT * FROM sys.tables WHERE name = 'Customers'
    )
    BEGIN
        CREATE TABLE Customers (
            Id INT IDENTITY(1,1) PRIMARY KEY,
            FirstName NVARCHAR(100) NOT NULL,
            LastName NVARCHAR(100) NOT NULL,
            MobileNumber NVARCHAR(20) NOT NULL,
            Address NVARCHAR(500) NOT NULL,
            CreatedAt DATETIME DEFAULT GETDATE()
        );
    END
    """
    try:
        conn = get_connection()
        cursor = conn.cursor()
        cursor.execute(create_table_sql)
        conn.commit()
        cursor.close()
        conn.close()
        logging.info("Database initialized successfully - Customers table is ready.")
        _db_initialized = True
        return True
    except Exception as e:
        logging.error(f"Database init failed: {str(e)}")
        return False

@app.before_request
def ensure_db():
    global _db_initialized
    if not _db_initialized:
        init_db()

@app.route("/", methods=["GET"])
def home():
    return jsonify({
        "success": True,
        "message": "Backend API Running",
        "server": DB_SERVER,
        "database": DB_DATABASE
    })

@app.route("/health/db", methods=["GET"])
def db_health():
    try:
        conn = get_connection()
        cursor = conn.cursor()
        cursor.execute("SELECT 1")
        result = cursor.fetchone()
        cursor.close()
        conn.close()
        return jsonify({
            "success": True,
            "message": "Database connection successful",
            "result": result[0] if result else None
        })
    except Exception as e:
        logging.error(f"Database health check failed: {str(e)}")
        return jsonify({
            "success": False,
            "message": f"Database connection failed: {str(e)}"
        }), 500

@app.route("/api/customers", methods=["POST"])
def save_customer():
    try:
        data = request.json
        first_name = data.get("firstName")
        last_name = data.get("lastName")
        mobile_number = data.get("mobileNumber")
        address = data.get("address")
        if not first_name:
            return jsonify({"success": False, "message": "First Name is required"}), 400
        if not last_name:
            return jsonify({"success": False, "message": "Last Name is required"}), 400
        if not mobile_number:
            return jsonify({"success": False, "message": "Mobile Number is required"}), 400
        if not address:
            return jsonify({"success": False, "message": "Address is required"}), 400
        conn = get_connection()
        cursor = conn.cursor()
        query = """
        INSERT INTO Customers (FirstName, LastName, MobileNumber, Address)
        VALUES (?, ?, ?, ?)
        """
        cursor.execute(query, first_name, last_name, mobile_number, address)
        conn.commit()
        cursor.close()
        conn.close()
        logging.info("Customer %s %s saved successfully.", first_name, last_name)
        return jsonify({"success": True, "message": "Customer saved successfully"})
    except Exception as e:
        logging.error(f"Error saving customer: {str(e)}")
        return jsonify({"success": False, "message": f"Error saving customer: {str(e)}"}), 500

@app.route("/api/customers", methods=["GET"])
def get_customers():
    try:
        conn = get_connection()
        cursor = conn.cursor()
        cursor.execute("SELECT * FROM Customers ORDER BY FirstName, LastName")
        columns = [column[0] for column in cursor.description]
        customers = []
        for row in cursor.fetchall():
            customers.append(dict(zip(columns, row)))
        cursor.close()
        conn.close()
        return jsonify({"success": True, "customers": customers})
    except Exception as e:
        logging.error(f"Error retrieving customers: {str(e)}")
        return jsonify({"success": False, "message": f"Error retrieving customers: {str(e)}"}), 500

# Event Grid webhook endpoint for Key Vault secret refresh
@app.route("/keyvault/refresh", methods=["POST"])
def keyvault_refresh():
    event = request.json
    # Event Grid schema: event['data']['objectName'] is the secret name
    secret_name = event['data']['objectName']
    refresh_secret(secret_name)
    return jsonify({"success": True, "message": f"Secret '{secret_name}' refreshed."})

if __name__ == "__main__":
    app.run(host=HOST, port=PORT, debug=False)
    
```




Just Normal Refresh when auth Fails

```python
from flask import Flask, request, jsonify
from flask_cors import CORS
from dotenv import load_dotenv
import pyodbc
import logging
import os
import threading
import time
from azure.identity import DefaultAzureCredential
from azure.keyvault.secrets import SecretClient

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")

# Load Environment Variables
load_dotenv()

app = Flask(__name__)
CORS(app)

KEY_VAULT_URL = os.getenv("KEY_VAULT_URL")
credential = DefaultAzureCredential()
secret_client = SecretClient(vault_url=KEY_VAULT_URL, credential=credential) if KEY_VAULT_URL else None

DB_SERVER = os.getenv("DB_SERVER")
DB_DATABASE = os.getenv("DB_DATABASE")
DB_DRIVER = os.getenv("DB_DRIVER", "ODBC Driver 18 for SQL Server")
DB_TRUST_CERT = os.getenv("DB_TRUST_CERT", "no")
HOST = os.getenv("HOST", "0.0.0.0")
PORT = int(os.getenv("PORT", 5000))

# Secret cache and lock
_secret_cache = {}
_cache_lock = threading.Lock()

def get_secret_from_keyvault(secret_name, force_refresh=False):
    """Get secret from Azure Key Vault with in-memory caching."""
    global _secret_cache
    with _cache_lock:
        if not force_refresh and secret_name in _secret_cache:
            return _secret_cache[secret_name]
        if secret_client:
            secret = secret_client.get_secret(secret_name).value
            _secret_cache[secret_name] = secret
            return secret
        else:
            return os.getenv(secret_name.upper().replace('-', '_'))

def get_connection():
    """Get database connection, refresh secret on authentication failure."""
    try:
        db_username = get_secret_from_keyvault("sql-admin-username")
        db_password = get_secret_from_keyvault("sql-admin-password")
        if not db_username or not db_password:
            raise Exception("Database credentials not found in Key Vault or environment variables")
        connection_string = (
            f"DRIVER={{{DB_DRIVER}}};"
            f"SERVER={DB_SERVER};"
            f"DATABASE={DB_DATABASE};"
            f"UID={db_username};"
            f"PWD={db_password};"
            f"Encrypt=yes;"
            f"TrustServerCertificate={DB_TRUST_CERT};"
            f"Connection Timeout=30;"
        )
        logging.info(f"Connecting to database server: {DB_SERVER}")
        try:
            return pyodbc.connect(connection_string)
        except pyodbc.Error as e:
            # If authentication fails, force refresh and retry once
            logging.warning("DB authentication failed, refreshing secrets and retrying...")
            db_username = get_secret_from_keyvault("sql-admin-username", force_refresh=True)
            db_password = get_secret_from_keyvault("sql-admin-password", force_refresh=True)
            connection_string = (
                f"DRIVER={{{DB_DRIVER}}};"
                f"SERVER={DB_SERVER};"
                f"DATABASE={DB_DATABASE};"
                f"UID={db_username};"
                f"PWD={db_password};"
                f"Encrypt=yes;"
                f"TrustServerCertificate={DB_TRUST_CERT};"
                f"Connection Timeout=30;"
            )
            return pyodbc.connect(connection_string)
    except Exception as e:
        logging.error(f"Database connection error: {str(e)}")
        raise

_db_initialized = False

def init_db():
    """Create the Customers table if it doesn't exist."""
    global _db_initialized
    if _db_initialized:
        return True
    create_table_sql = """
    IF NOT EXISTS (
        SELECT * FROM sys.tables WHERE name = 'Customers'
    )
    BEGIN
        CREATE TABLE Customers (
            Id INT IDENTITY(1,1) PRIMARY KEY,
            FirstName NVARCHAR(100) NOT NULL,
            LastName NVARCHAR(100) NOT NULL,
            MobileNumber NVARCHAR(20) NOT NULL,
            Address NVARCHAR(500) NOT NULL,
            CreatedAt DATETIME DEFAULT GETDATE()
        );
    END
    """
    try:
        conn = get_connection()
        cursor = conn.cursor()
        cursor.execute(create_table_sql)
        conn.commit()
        cursor.close()
        conn.close()
        logging.info("Database initialized successfully - Customers table is ready.")
        _db_initialized = True
        return True
    except Exception as e:
        logging.error(f"Database init failed:
 {str(e)}")
        return False

@app.before_request
def ensure_db():
    global _db_initialized
    if not _db_initialized:
        init_db()

@app.route("/", methods=["GET"])
def home():
    return jsonify({
        "success": True,
        "message": "Backend API Running",
        "server": DB_SERVER,
        "database": DB_DATABASE
    })

@app.route("/health/db", methods=["GET"])
def db_health():
    try:
        conn = get_connection()
        cursor = conn.cursor()
        cursor.execute("SELECT 1")
        result = cursor.fetchone()
        cursor.close()
        conn.close()
        return jsonify({
            "success": True,
            "message": "Database connection successful",
            "result": result[0] if result else None
        })
    except Exception as e:
        logging.error(f"Database health check failed: {str(e)}")
        return jsonify({
            "success": False,
            "message": f"Database connection failed: {str(e)}"
        }), 500

@app.route("/api/customers", methods=["POST"])
def save_customer():
    try:
        data = request.json
        first_name = data.get("firstName")
        last_name = data.get("lastName")
        mobile_number = data.get("mobileNumber")
        address = data.get("address")
        if not first_name:
            return jsonify({"success": False, "message": "First Name is required"}), 400
        if not last_name:
            return jsonify({"success": False, "message": "Last Name is required"}), 400
        if not mobile_number:
            return jsonify({"success": False, "message": "Mobile Number is required"}), 400
        if not address:
            return jsonify({"success": False, "message": "Address is required"}), 400
        conn = get_connection()
        cursor = conn.cursor()
        query = """
        INSERT INTO Customers (FirstName, LastName, MobileNumber, Address)
        VALUES (?, ?, ?, ?)
        """
        cursor.execute(query, first_name, last_name, mobile_number, address)
        conn.commit()
        cursor.close()
        conn.close()
        logging.info("Customer %s %s saved successfully.", first_name, last_name)
        return jsonify({"success": True, "message": "Customer saved successfully"})
    except Exception as e:
        logging.error(f"Error saving customer: {str(e)}")
        return jsonify({"success": False, "message": f"Error saving customer: {str(e)}"}), 500

@app.route("/api/customers", methods=["GET"])
def get_customers():
    try:
        conn = get_connection()
        cursor = conn.cursor()
        cursor.execute("SELECT * FROM Customers ORDER BY FirstName, LastName")
        columns = [column[0] for column in cursor.description]
        customers = []
        for row in cursor.fetchall():
            customers.append(dict(zip(columns, row)))
        cursor.close()
        conn.close()
        return jsonify({"success": True, "customers": customers})
    except Exception as e:
        logging.error(f"Error retrieving customers: {str(e)}")
        return jsonify({"success": False, "message": f"Error retrieving customers: {str(e)}"}), 500

if __name__ == "__main__":
    app.run(host=HOST, port=PORT, debug=False)
```