# Retail Sales Pipeline

An end-to-end data pipeline built on the Olist Brazilian e-commerce dataset.
Raw CSVs are loaded into Snowflake, modelled with dbt into a star schema, and
reported in Power BI. The focus is revenue and delivery performance: did orders
arrive when promised? At Coles, I checked incoming deliveries against what was
ordered and expected, and this project applies the same question to data: did
each order arrive complete and on time?

> **Status:** Raw data loaded and verified in Snowflake. Staging models and a star
> schema built in dbt, with 19 data tests passing. Next: incremental loading with
> Streams and Tasks, then the Power BI dashboard.

## Architecture

```
Kaggle CSVs (Olist)
   │
   ▼
Snowflake RAW schema        (data loaded untouched)
   │
   ▼
dbt staging models          (clean, rename, cast)   → views   ANALYTICS_STAGING
   │
   ▼
dbt marts: star schema      (fact + dimensions)     → tables  ANALYTICS_MARTS
   │
   ▼
Power BI dashboard          (revenue, late deliveries)        [planned]
```

## Tech stack
- **Snowflake**: cloud data warehouse
- **dbt Core** (`dbt-snowflake`): SQL transformations, tests and documentation
- **Python 3.14**: runs dbt in a virtual environment
- **Git and GitHub**: version control
- **Power BI**: dashboard (planned)

## Data
Source: [Olist Brazilian E-Commerce Public Dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) on Kaggle.

| Table       | Source file                    | Rows loaded |
|-------------|--------------------------------|-------------|
| orders      | olist_orders_dataset.csv       | 99,441      |
| order_items | olist_order_items_dataset.csv  | 112,650     |
| customers   | olist_customers_dataset.csv    | 99,441      |
| products    | olist_products_dataset.csv     | 32,951      |

Each count was checked against the row count of its CSV file (lines minus the header).

## Project structure
```
retail-sales-pipeline/
├── README.md
├── .gitignore
├── images/
│   └── lineage_graph.png
└── retail_pipeline/                  # dbt project
    ├── dbt_project.yml
    └── models/
        ├── staging/
        │   ├── sources.yml
        │   ├── schema.yml            # staging tests
        │   ├── stg_orders.sql
        │   ├── stg_order_items.sql
        │   ├── stg_customers.sql
        │   └── stg_products.sql
        └── marts/
            ├── schema.yml            # mart tests and descriptions
            ├── fact_order_items.sql
            ├── dim_customers.sql
            ├── dim_products.sql
            └── dim_date.sql
```

## How it was built

### 1. Snowflake setup and cost control
- **Warehouse `RETAIL_WH`:** XSMALL, with `AUTO_SUSPEND = 60`, so it only runs (and costs credits) while queries run.
- **Database `RETAIL_DB` and schema `RAW`:** hold the untouched source data.
- **Resource monitor `RETAIL_RM`:** a 5-credit cap. It notifies at 80% and suspends the warehouse at 100%.

### 2. Raw data load
- **CSV file format:** skips the header, handles quoted fields, and treats empty strings as NULL.
- **Internal stage `raw_stage`:** the four CSVs were uploaded here through Snowsight.
- **`COPY INTO`:** loads each file into a table whose columns match the CSV exactly, keeping the dataset's own spelling `lenght`.
- **`ON_ERROR = 'ABORT_STATEMENT'`:** one bad row stops the load, so nothing is ever half-loaded without anyone noticing.

### 3. dbt connection with key-pair authentication
Snowflake is retiring password-only sign-in, so dbt connects with an RSA key pair:
- The private key (`.p8`, passphrase-protected) stays on the local machine.
- Snowflake holds only the public key, set with `ALTER USER ... SET RSA_PUBLIC_KEY`.
- dbt's connection file, `profiles.yml`, lives in `~/.dbt/`, outside the repo.

### 4. dbt project setup
- A Python virtual environment (`.venv`) isolates the project's dependencies.
- `pip install dbt-snowflake` installs dbt Core and the Snowflake adapter.
- `dbt init retail_pipeline` created the project, and `dbt debug` confirmed the Snowflake connection.
- Folder-level config in `dbt_project.yml`: staging models build as **views**, marts as **tables**.

### 5. Staging models (views)
One model per raw table, light cleaning only, with no business logic:

| Model | What it does |
|-------|--------------|
| `stg_orders` | Lowercases the status; renames timestamps to `purchased_at`, `delivered_at`, `estimated_delivery_at` |
| `stg_order_items` | Keeps the item, product, seller, price and freight columns |
| `stg_customers` | Keeps the customer IDs, city and state |
| `stg_products` | Replaces missing categories with `'unknown'` |

### 6. Star schema (tables)
**Grain of the fact table: one row per order item.** Price and freight are recorded per item, and one order can contain several items.

| Model | Type | Contents |
|-------|------|----------|
| `fact_order_items` | Fact | Composite key `order_item_key`, price, freight, `item_total`, `days_vs_estimate`, `is_late` |
| `dim_customers` | Dimension | Who placed the order: city, state |
| `dim_products` | Dimension | What was sold: category, weight |
| `dim_date` | Dimension | When: year, month, month name, day of week |

`is_late` is true when an order was delivered after its estimated date. Undelivered orders count as not late.

### 7. Tests and documentation
**19 data tests, all passing:**
- `unique` and `not_null` on every primary key, including the fact table's `order_item_key`, which confirms the grain.
- `relationships` from the fact table to `dim_customers` and `dim_products`, so there are no orphan rows.
- `accepted_values` on order status.

`dbt docs` generates model and column descriptions plus the lineage graph:

![dbt lineage graph](images/lineage_graph.png)

## How to run it

**Prerequisites:** a Snowflake account, Python 3.10 or later, and Git.

1. Run the Snowflake setup and raw load SQL (sections 1 and 2 above) in a Snowsight worksheet.
2. Generate an RSA key pair and assign the public key to your Snowflake user.
3. Set up Python and dbt:
   ```bash
   python -m venv .venv
   source .venv/Scripts/activate      # Windows (Git Bash)
   # source .venv/bin/activate        # macOS / Linux
   pip install dbt-snowflake
   ```
4. Create `~/.dbt/profiles.yml` with a `retail_pipeline` profile (type `snowflake`,
   key-pair authentication, database `RETAIL_DB`, warehouse `RETAIL_WH`, schema `ANALYTICS`).
5. Build, test and document:
   ```bash
   cd retail_pipeline
   dbt debug            # check the connection
   dbt build            # run all models and tests in dependency order
   dbt docs generate    # build the documentation site
   dbt docs serve       # open it in a browser
   ```

## Design decisions
- **Raw data is loaded untouched.** All cleaning happens downstream in dbt, so the source can always be reprocessed.
- **Three layers, one job each:** raw stores, staging cleans, marts model the business. Problems are easier to trace.
- **Staging as views, marts as tables:** views are free to store and always current; tables are fast for Power BI.
- **Star schema at order-item grain:** simple joins for BI, and each measure (such as `item_total`) defined once.
- **Tests in the pipeline:** errors are caught before they reach a dashboard.
- **Cost control from day one:** smallest warehouse, auto-suspend after 60 seconds, and a credit cap.
- **No secrets in the repo:** `profiles.yml`, `.venv/`, `target/`, `logs/` and `*.p8` are git-ignored.
- **Key-pair authentication instead of a password:** more secure, and the standard for automated pipelines.

## What I learned
- **Snowflake authentication:** password-only sign-in is being retired, so I set up key-pair authentication for dbt.
- **Case-sensitive usernames:** `ALTER USER` failed with "does not exist" because my username is stored with mixed case. Wrapping it in double quotes (`'"' || CURRENT_USER() || '"'`) fixed it.
- **"Invalid public key":** copying the key by hand added line breaks and extra characters. Stripping the header, footer and line breaks with `grep -v | tr -d` fixed it.
- **Python on Windows:** a Microsoft Store shortcut intercepted the `python` command. Turning off the App execution aliases fixed it.
- **The DAG:** dbt builds the dependency graph from `ref()` and `source()`, so it works out the build order and runs independent models in parallel.
- **Git workflow:** a push was rejected after I edited the README on GitHub. `git pull --rebase` brought the change down, and now I pull at the start of each session.

## Next steps
- [x] dbt sources and staging models
- [x] Star schema marts (fact table at order-item grain, plus dimensions)
- [x] dbt tests and documentation (lineage graph)
- [ ] Incremental loading with a Snowflake Stream and Task
- [ ] Power BI dashboard
- [ ] Future: orchestration with Airflow, scheduled dbt runs, and data quality alerts
