# realtime_event_data_warehouse

## Project overview
ClickHouse demo warehouse for product analytics. Events land in `raw.events`, flow through materialized views into `core.events` and downstream marts for aggregated metrics. Everything runs locally with Docker Compose and a lightweight Python loader that streams synthetic data.

```
[loader] --> raw.events --(MV core.mv_from_raw)--> core.events --(MV mart.mv_daily_user_metrics)--> mart.daily_user_metrics
```

The pipeline is fully deterministic: rerunning the init scripts or loader safely recreates objects and replays data without side effects.

## What's inside
- `docker-compose.yml` – ClickHouse server plus optional client container.
- `.env.example` – Default connection settings; copy to `.env` before running.
- `Makefile` – Helper targets for lifecycle, initialization, loading, and queries.
- `sql/` – Ordered DDL and example analytics queries.
- `config/` – ClickHouse user override that provisions the `loader` account.
- `loader/` – Python 3.11 event generator using `clickhouse-connect`.
- `scripts/` – Startup helper (`wait_for_ch.sh`) and database initializer (`init_db.sh`).

## Prerequisites
- Docker and Docker Compose Plugin (v2).
- Python 3.11 with `pip` (for the loader).
- Bash-compatible shell (for the helper scripts and Makefile).

## Quickstart
1. Copy environment defaults: `cp .env.example .env`
2. Start ClickHouse: `make up`
3. Initialize databases, tables, and views: `make init-db`
4. (Optional) Install loader deps: `python3 -m pip install -r loader/requirements.txt`
5. Load synthetic sample data (~50k events across ~10 days): `make load-sample`
6. Run example analytics queries: `make query`

## Example queries
The `sql/90_example_queries.sql` script prints several analytics blocks. Expect shapes similar to:
- **DAU** – two columns `event_date` (Date) and `dau` (UInt64).
- **WAU / MAU** – grouped by week or month, unique user counts.
- **Retention 1/7/28** – cohort table with columns `cohort_day`, `cohort_size`, `d1_ret`, `d7_ret`, `d28_ret` (%).
- **Simple funnel** – single-row summary with counts per step and conversion rates.

## Customizing the event schema
- Extend `sql/10_raw_events.sql` with new attributes or codecs.
- Add the same fields to `sql/20_core_events.sql` and project them inside `sql/30_mv_raw_to_core.sql` using the appropriate `JSONExtract*` helpers.
- For derived marts, adjust `sql/40_mart_daily_user_metrics.sql` and `sql/50_mv_core_to_daily_metrics.sql` to aggregate or summarize the new fields.
- Update `loader/generate_events.py` to emit new properties so materialized views populate them automatically.

## Performance notes
- `raw.events` partitions by `toYYYYMM(event_date)` and orders by `(event_date, user_id, event_time)` for efficient range scans.
- The `DoubleDelta + LZ4` codec on `event_time` reduces storage without sacrificing query speed.
- `LowCardinality` columns keep dictionaries for dimensions like `event_name`, `source`, and `device` to shrink storage and accelerate group-bys.
- JSON properties are extracted once in `core.events` so downstream SQL hits typed fields.
- `SummingMergeTree` on `mart.daily_user_metrics` maintains rolling aggregates that materialized views update incrementally.

## Cleanup
- Stop services: `make down`
- Remove the Docker volume manually if needed: `docker volume rm realtime_event_data_warehouse_ch_data`

## Troubleshooting
- **Ports already in use** – Adjust `CH_HTTP_PORT` or `CH_NATIVE_PORT` in `.env` before `make up`.
- **ClickHouse not ready** – `scripts/wait_for_ch.sh` waits up to 120s; check `make logs` for details if it keeps failing.
- **Loader fails to connect** – Verify `.env` values and confirm the `loader` user credentials match `config/loader-user.xml`.
- **Missing Python deps** – Run `python3 -m pip install -r loader/requirements.txt` in your environment.
- **Stale objects after schema change** – Run `make down` to drop the volume, then `make up` and `make init-db` to recreate everything cleanly.

## License
MIT
