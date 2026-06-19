#!/bin/sh
set -e

echo "=== Starting entrypoint script ==="

# Detect the installed msodbcsql18 driver .so file and update odbcinst.ini
echo "Searching for ODBC driver..."
DRIVER_SO=$(find /opt/microsoft/msodbcsql18/lib64 -name 'libmsodbcsql-18.*.so.*' 2>/dev/null | sort | tail -1)

if [ -z "$DRIVER_SO" ]; then
    echo "ERROR: Could not find msodbcsql18 .so file under /opt/microsoft/msodbcsql18/lib64"
    echo "Listing contents of /opt/microsoft/msodbcsql18:"
    ls -laR /opt/microsoft/msodbcsql18/ || echo "Directory not found"
    exit 1
fi

echo "Using ODBC driver: $DRIVER_SO"

# Write correct odbcinst.ini to /tmp (writable by non-root)
echo "Creating ODBC configuration..."
mkdir -p /tmp/odbc
cat > /tmp/odbc/odbcinst.ini <<EOF
[ODBC Driver 18 for SQL Server]
Description=Microsoft ODBC Driver 18 for SQL Server
Driver=$DRIVER_SO
UsageCount=1
EOF

export ODBCSYSINI=/tmp/odbc

echo "odbcinst.ini written to $ODBCSYSINI:"
cat /tmp/odbc/odbcinst.ini

echo "=== Entrypoint script completed successfully ==="
echo "Starting application..."

# Hand off to the main command
exec "$@"
