"""The built pages: the order checker must stay offline, and the numbers it quotes must match the tables."""
import csv
import re
import subprocess
import sys

import pytest

from test_pipeline import ROOT


@pytest.fixture(scope="module")
def checker():
    subprocess.run([sys.executable, str(ROOT / "site/build.py")], check=True, capture_output=True)
    return (ROOT / "site/public/check/index.html").read_text(encoding="utf-8")


def test_checker_blocks_every_network_request(checker):
    policy = re.search(r'http-equiv="Content-Security-Policy" content="([^"]+)"', checker).group(1)
    rules = dict(r.strip().split(" ", 1) for r in policy.split(";"))
    assert rules == {"default-src": "'none'", "style-src": "'unsafe-inline'", "script-src": "'unsafe-inline'", "base-uri": "'none'", "form-action": "'none'"}
    assert not re.search(r"<(script|link|img|iframe)[^>]+(src|href)=", checker)
    assert not re.search(r"\bfetch\(|XMLHttpRequest|WebSocket|sendBeacon|localStorage", checker)


def test_the_engine_was_pasted_in(checker):
    assert "function changeCheck(" in checker and "/*ENGINE*/" not in checker and "\nexport " not in checker


def test_quoted_false_alarm_shares_match_the_table(checker):
    with open(ROOT / "dashboard/data/pretend_dates.csv", encoding="utf-8") as f:
        share = {r["orders"]: float(r["after_all_checks"]) for r in csv.DictReader(f) if r["compared_with"].startswith("same")}
    assert f"about {share['2% samples']:.0%} of the time in small samples, and {share['all']:.0%} of the time in the full data" in checker
