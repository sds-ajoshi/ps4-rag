# ==== PS-4 RAG — Starter Makefile ===========================================
# Usage examples:
#   make up                     # start Qdrant + OpenSearch via docker-compose
#   make venv install           # create venv and install deps
#   make ingest TAR=data/train.tar
#   make index
#   make retrieve QUERY="what is xyz?"
#   make submit QUERIES=data/queries.csv K=10
#   make eval PRED=out/submission GOLD=data/gold.json K=10
#   make down                   # stop services
# ============================================================================

SHELL := /bin/bash
PYTHON := .venv/bin/python
PIP := .venv/bin/pip
SRC := src
PYTHONPATH := $(abspath $(SRC))

# Default params (override at call-time)
TAR ?= data/train.tar
QUERIES ?= data/queries.csv
PRED ?= out/submission
GOLD ?= data/gold.json
K ?= 10
QUERY ?=

# ----------------------------------------------------------------------------
# Meta targets
# ----------------------------------------------------------------------------
.PHONY: help
help:
	@echo "Targets:"
	@echo "  up / down         - Start/stop vector/db services via docker-compose"
	@echo "  venv              - Create local Python venv (.venv)"
	@echo "  install           - Install requirements.txt into venv"
	@echo "  ingest            - Untar and parse corpus -> data/chunks.jsonl"
	@echo "  index             - Build BM25 + Vector indices"
	@echo "  retrieve          - Test a single query (prints results)"
	@echo "  submit            - Generate per-query JSONs and zip for submission"
	@echo "  eval              - Compute Precision@K, Recall@K, NDCG (weighted)"
	@echo "  clean             - Remove build outputs (not raw data)"
	@echo ""
	@echo "Vars: TAR=$(TAR)  QUERIES=$(QUERIES)  PRED=$(PRED)  GOLD=$(GOLD)  K=$(K)"

# ----------------------------------------------------------------------------
# Docker services (Qdrant + OpenSearch)
# ----------------------------------------------------------------------------
.PHONY: up down
up:
	docker compose -f docker/docker-compose.yml up -d

down:
	docker compose -f docker/docker-compose.yml down

# ----------------------------------------------------------------------------
# Python env
# ----------------------------------------------------------------------------
.venv:
	python3 -m venv .venv
	@echo "Venv created at .venv"

.PHONY: venv
venv: .venv

.PHONY: install
install: venv
	@if [ -f requirements.txt ]; then \
		$(PIP) install -U pip && $(PIP) install -r requirements.txt; \
	else \
		echo "requirements.txt not found; skipping installs"; \
	fi

# ----------------------------------------------------------------------------
# Pipeline
# ----------------------------------------------------------------------------
DATA_CHUNKS := data/chunks.jsonl

.PHONY: ingest
ingest: install
	@mkdir -p data/raw data/index out/submission
	@if [ ! -f "$(TAR)" ]; then echo "ERR: TAR not found at $(TAR)"; exit 1; fi
	@echo ">> Ingesting from $(TAR)"
	@PYTHONPATH=$(PYTHONPATH) $(PYTHON) $(SRC)/ingestion/ingest.py \
		--tar "$(TAR)" --out "$(DATA_CHUNKS)" || \
		(echo "NOTE: implement $(SRC)/ingestion/ingest.py"; exit 1)

.PHONY: index
index: install
	@if [ ! -f "$(DATA_CHUNKS)" ]; then echo "ERR: chunks not found at $(DATA_CHUNKS). Run 'make ingest'."; exit 1; fi
	@echo ">> Building BM25 index"
	@PYTHONPATH=$(PYTHONPATH) $(PYTHON) $(SRC)/indexing/build_index.py \
		--engine bm25 --in "$(DATA_CHUNKS)" || \
		(echo "NOTE: implement BM25 path in $(SRC)/indexing/build_index.py"; exit 1)
	@echo ">> Building Vector index"
	@PYTHONPATH=$(PYTHONPATH) $(PYTHON) $(SRC)/indexing/build_index.py \
		--engine vector --in "$(DATA_CHUNKS)" || \
		(echo "NOTE: implement vector path in $(SRC)/indexing/build_index.py"; exit 1)

.PHONY: retrieve
retrieve: install
	@if [ -z "$(QUERY)" ]; then echo "Usage: make retrieve QUERY='your question'"; exit 1; fi
	@echo ">> Retrieving for: $(QUERY)"
	@PYTHONPATH=$(PYTHONPATH) $(PYTHON) $(SRC)/retrieval/query.py \
		--query "$(QUERY)" --k $(K) || \
		(echo "NOTE: implement $(SRC)/retrieval/query.py"; exit 1)

.PHONY: submit
submit: install
	@if [ ! -f "$(QUERIES)" ]; then echo "ERR: queries CSV not found at $(QUERIES)"; exit 1; fi
	@mkdir -p $(PRED)
	@echo ">> Generating submission JSONs to $(PRED) with K=$(K)"
	@PYTHONPATH=$(PYTHONPATH) $(PYTHON) $(SRC)/retrieval/query.py \
		--queries "$(QUERIES)" --out "$(PRED)" --k $(K) --submit || \
		(echo "NOTE: add --queries/--out/--submit handling in query.py"; exit 1)
	@cd $(PRED) && zip -r ../PrajnaLabs_PS4.zip . && echo "Wrote out/PrajnaLabs_PS4.zip"

.PHONY: eval
eval: install
	@if [ ! -d "$(PRED)" ]; then echo "ERR: predictions folder not found at $(PRED)"; exit 1; fi
	@if [ ! -f "$(GOLD)" ]; then echo "ERR: gold file not found at $(GOLD)"; exit 1; fi
	@echo ">> Evaluating PRED=$(PRED) vs GOLD=$(GOLD) (K=$(K))"
	@PYTHONPATH=$(PYTHONPATH) $(PYTHON) $(SRC)/evaluation/eval.py \
		--pred "$(PRED)" --gold "$(GOLD)" --k $(K) || \
		(echo "NOTE: implement $(SRC)/evaluation/eval.py"; exit 1)

# ----------------------------------------------------------------------------
# Utilities
# ----------------------------------------------------------------------------
.PHONY: clean
clean:
	rm -rf data/chunks.jsonl out/PrajnaLabs_PS4.zip
	@echo "Cleaned outputs (kept raw data)."

