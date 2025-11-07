COMPOSE = docker compose
PYTHON = python3

.PHONY: up down logs init-db load-sample query

up:
	$(COMPOSE) up -d

down:
	$(COMPOSE) down -v

logs:
	$(COMPOSE) logs -f ch

init-db:
	./scripts/init_db.sh

load-sample:
	set -a; [ -f .env ] && . ./.env; set +a; \
	$(PYTHON) loader/generate_events.py --days 10 --users 500 --events-per-user 10 --seed 42

query:
	$(COMPOSE) exec -T ch clickhouse-client -n < sql/90_example_queries.sql
