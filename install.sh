#!/bin/bash

set -eu

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"

cd "$ROOT_DIR"

# Keep scripts usable even if the package was copied/extracted from Windows.
find . -type f \( -name "*.sh" -o -name "*.py" -o -name "*.sql" -o -name "*.env" -o -name "*.md" -o -name "*.json" \) -exec sed -i 's/\r$//' {} \;

find . -type d -exec chmod 755 {} \;
find . -type f -exec chmod 644 {} \;
chmod 755 collectors/linux/collect_oracle_health.sh
chmod 755 install.sh

if [ -f ai/analyze_findings.py ]; then
  chmod 755 ai/analyze_findings.py
fi

if [ -f ai/local_rag.py ]; then
  chmod 755 ai/local_rag.py
fi

if [ -f ai/analyze_findings.sh ]; then
  chmod 755 ai/analyze_findings.sh
fi

if [ -f ai/send_client_sql_report.sh ]; then
  chmod 755 ai/send_client_sql_report.sh
fi

if [ -f tools/discover_linux_env.sh ]; then
  chmod 755 tools/discover_linux_env.sh
fi

mkdir -p output
mkdir -p analytics/history

echo "Oracle DBRE Agent permissions fixed."
echo "Text files normalized to Unix LF."
echo "HTML email attachment support enabled."
echo "Run:"
echo "  ./tools/discover_linux_env.sh"
echo "  ./collectors/linux/collect_oracle_health.sh config/MLGLNXPORA01.env"
echo "  ./ai/send_client_sql_report.sh /home/oracle/oracle-dbre-agent config/MLGLNXPORA01.env leandrolps@gmail.com"
