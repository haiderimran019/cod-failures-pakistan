PY = .venv/bin/python
.PHONY: help setup all test site
help:   ## show these commands
	@grep -E '^[a-z]+:.*##' $(MAKEFILE_LIST) | sed 's/:.*##/  -/'
setup:  ## install the Python packages
	python3 -m venv .venv && .venv/bin/pip install -q -r requirements.txt
all:    ## run everything on the Kaggle CSV in data/raw/
	./run_all.sh && $(PY) verify/verify_headline.py && $(PY) model/return_risk.py && node verify/pretend_dates.mjs && $(PY) site/build.py
test:   ## run the pipeline on made-up data and check it, no download needed
	$(PY) -m pytest -q tests && npm test
site:   ## build the dashboard and the order checker into site/public
	$(PY) site/build.py
