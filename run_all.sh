#!/usr/bin/env bash
# Rebuild the whole analysis from the raw CSV. Run from the repo root:
#   ./run_all.sh
# Needs: data/raw/Pakistan Largest Ecommerce Dataset.csv (download from Kaggle)
# Uses the system sqlite3 on macOS (another copy, from the Android SDK, can be earlier on PATH).
# Override with: SQLITE=/path/to/sqlite3 ./run_all.sh
set -euo pipefail
cd "$(dirname "$0")"
SQLITE="${SQLITE:-$([ -x /usr/bin/sqlite3 ] && echo /usr/bin/sqlite3 || command -v sqlite3)}"
RAW="data/raw/Pakistan Largest Ecommerce Dataset.csv"
DB=data/cod.db

[ -f "$RAW" ] || { echo "Missing: $RAW (see README, Data)" >&2; exit 1; }
mkdir -p data/clean
rm -f "$DB"
for f in sql/[0-9]*.sql; do
  echo "== $f"
  "$SQLITE" -bail -header -column "$DB" < "$f"
done
