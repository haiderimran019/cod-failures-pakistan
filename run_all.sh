#!/usr/bin/env bash
# Rebuild the whole analysis from the raw CSV. Run from the repo root:
#   ./run_all.sh
# Needs: data/raw/Pakistan Largest Ecommerce Dataset.csv (download from Kaggle)
set -euo pipefail
cd "$(dirname "$0")"
SQLITE=/usr/bin/sqlite3   # pinned: another sqlite3 (Android SDK) is earlier on PATH
DB=data/cod.db

rm -f "$DB"
for f in sql/0*.sql sql/1*.sql; do
  echo "== $f"
  "$SQLITE" -header -column "$DB" < "$f"
done
