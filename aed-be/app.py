from flask import Flask, request, jsonify
from flask_cors import CORS
from dotenv import load_dotenv
import pyodbc
import logging
import os
from azure.identity import DefaultAzureCredential
from azure.keyvault.secrets import SecretClient

# Application Insights imports
from opencensus.ext.azure.log_exporter import AzureLogHandler
from opencensus.ext.azure.trace_exporter import AzureExporter
from opencensus.trace.samplers import ProbabilitySampler
from opencensus.ext.flask.flask_middleware import FlaskMiddleware

# Load Environment Variables
load_dotenv()

# Flask App
app = Flask(__name__)
CORS(app)

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(name)s %(message)s"
)
logger = logging.getLogger("myapp-backend")

# Application Insights Connection String
APPINSIGHTS_KEY = os.getenv("APPLICATIONINSIGHTS_CONNECTION_STRING")
logger.info(f"APPINSIGHTS_KEY present: {bool(APPINSIGHTS_KEY)}")

# Add Application Insights handler if connection string is present
if APPINSIGHTS_KEY:
    try:
        logger.addHandler(AzureLogHandler(connection_string=APPINSIGHTS_KEY))
        logger.info("Application Insights handler added successfully")
    except Exception as e:
        logger.error(f"Failed to add Application Insights handler: {str(e)}")

# Add Flask Middleware for distributed tracing
if APPINSIGHTS_KEY:
    try:
        middleware = FlaskMiddleware(
            app,
            exporter=AzureExporter(connection_string=APPINSIGHTS_KEY),
            sampler=ProbabilitySampler(1.0),
        )
        logger.info("Flask Application Insights middleware added successfully")
    except Exception as e:
        logger.error(f"Failed to add Flask middleware: {str(e)}")

# Azure Key Vault Configuration
KEY_VAULT_URL = os.getenv("KEY_VAULT_URL")
credential = DefaultAzureCredential()
secret_client = SecretClient(vault_url=KEY_VAULT_URL, credential=credential) if KEY_VAULT_URL else None

if KEY_VAULT_URL:
    logger.info(f"Key Vault configured: {KEY_VAULT_URL}")
else:
    logger.warning("KEY_VAULT_URL not set - will use environment variables for secrets")

# Database Configuration
DB_HOST = os.getenv("DB_HOST")
DB_PORT = os.getenv("DB_PORT", "1433")
DB_NAME = os.getenv("DB_NAME")
DB_DRIVER = os.getenv("DB_DRIVER", "ODBC Driver 18 for SQL Server")
DB_TRUST_CERT = os.getenv("DB_TRUST_CERT", "yes").strip().lower()  # ✅ CHANGE 1

# Validate DB config
logger.info(f"Database config - Host: {DB_HOST}, Port: {DB_PORT}, Name: {DB_NAME}, Driver: {DB_DRIVER}")
if not DB_HOST or not DB_NAME:
    logger.error("ERROR: DB_HOST or DB_NAME not set in environment!")

# Host and Port
HOST = os.getenv("HOST", "0.0.0.0")
try:
    PORT = int(os.getenv("PORT", 5000))
except ValueError:
    logger.warning("Invalid PORT value, using default 5000")
    PORT = 5000


def get_secret_from_keyvault(secret_name):
    """Get secret from Azure Key Vault"""
    try:
        if secret_client:
            secret = secret_client.get_secret(secret_name)
            logger.info(f"Retrieved secret '{secret_name}' from Key Vault.")
            return secret.value
        else:
            logger.warning(f"Key Vault client not configured, using env var for '{secret_name}'.")
            return os.getenv(secret_name.upper().replace('-', '_'))
    except Exception as e:
        logger.error(f"Error retrieving secret {secret_name}: {str(e)}")
        return os.getenv(secret_name.upper().replace('-', '_'))


def get_connection():
    """Get database connection"""
    try:
        db_username = get_secret_from_keyvault("sql-admin-username")
        db_password = get_secret_from_keyvault("sql-admin-password")
        
        if not db_username or not db_password:
            raise Exception("Database credentials not found in Key Vault or environment variables")
        
        # ✅ CHANGE 2: Fix connection string format
        server_with_port = f"{DB_HOST},{DB_PORT}"
        
        connection_string = (
            f"DRIVER={{{DB_DRIVER}}};"
            f"SERVER={server_with_port};"
            f"DATABASE={DB_NAME};"
            f"UID={db_username};"
            f"PWD={db_password};"
            f"Encrypt=yes;"
            f"TrustServerCertificate={DB_TRUST_CERT};"
            f"Connection Timeout=30;"
        )
        logger.debug(f"Connecting to database: {server_with_port}/{DB_NAME}")
        return pyodbc.connect(connection_string)
    except Exception as e:
        logger.error(f"Database connection error: {str(e)}")
        raise


# Lazy database initialization - does NOT block startup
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
        logger.info("Database initialized successfully - Customers table is ready.")
        _db_initialized = True
        return True
    except Exception as e:
        logger.error(f"Database init failed: {str(e)}")
        return False


@app.before_request
def ensure_db():
    """Initialize database on first request (lazy init)"""
    global _db_initialized
    if not _db_initialized:
        logger.info("Initializing database on first request.")
        init_db()


# Health Check Route (No DB required)
@app.route("/", methods=["GET"])
def home():
    logger.info("Health check endpoint '/' called.")
    return jsonify({
        "success": True,
        "message": "Backend API Running",
        "host": DB_HOST,
        "database": DB_NAME,
        "appInsights": bool(APPINSIGHTS_KEY)
    })


# Health Check Route (With DB)
@app.route("/health/db", methods=["GET"])
def db_health():
    logger.info("Database health check endpoint '/health/db' called.")
    try:
        conn = get_connection()
        cursor = conn.cursor()
        cursor.execute("SELECT 1")
        result = cursor.fetchone()
        cursor.close()
        conn.close()
        logger.info("Database connection successful.")
        return jsonify({
            "success": True,
            "message": "Database connection successful",
            "result": result[0] if result else None
        })
    except Exception as e:
        logger.error(f"Database health check failed: {str(e)}")
        return jsonify({
            "success": False,
            "message": f"Database connection failed: {str(e)}"
        }), 503  # ✅ CHANGE 5


# Save Customer Route
@app.route("/api/customers", methods=["POST"])
def save_customer():
    logger.info("POST /api/customers called.")
    try:
        data = request.json

        first_name = data.get("firstName")
        last_name = data.get("lastName")
        mobile_number = data.get("mobileNumber")
        address = data.get("address")

        if not first_name:
            logger.warning("First Name is required.")
            return jsonify({"success": False, "message": "First Name is required"}), 400
        if not last_name:
            logger.warning("Last Name is required.")
            return jsonify({"success": False, "message": "Last Name is required"}), 400
        if not mobile_number:
            logger.warning("Mobile Number is required.")
            return jsonify({"success": False, "message": "Mobile Number is required"}), 400
        if not address:
            logger.warning("Address is required.")
            return jsonify({"success": False, "message": "Address is required"}), 400  # ✅ CHANGE 3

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

        logger.info(f"Customer {first_name} {last_name} saved successfully.")

        return jsonify({"success": True, "message": "Customer saved successfully"}), 201  # ✅ CHANGE 4

    except Exception as e:
        logger.error(f"Error saving customer: {str(e)}")
        return jsonify({"success": False, "message": f"Error saving customer: {str(e)}"}), 500


# Get Customers Route
@app.route("/api/customers", methods=["GET"])
def get_customers():
    logger.info("GET /api/customers called.")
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
        logger.info(f"Retrieved {len(customers)} customers.")
        return jsonify({"success": True, "customers": customers})
    except Exception as e:
        logger.error(f"Error retrieving customers: {str(e)}")
        return jsonify({"success": False, "message": f"Error retrieving customers: {str(e)}"}), 500


# Run App
if __name__ == "__main__":
    logger.info(f"Starting Flask app on {HOST}:{PORT}")
    logger.info(f"Database: {DB_HOST}:{DB_PORT}/{DB_NAME}")
    logger.info(f"Application Insights: {'Enabled' if APPINSIGHTS_KEY else 'Disabled'}")
    app.run(host=HOST, port=PORT, debug=False)