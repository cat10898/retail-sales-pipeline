# retail-sales-pipeline

\# Retail Sales Pipeline



An end-to-end data pipeline built on the Olist Brazilian e-commerce dataset.

Raw CSVs are loaded into Snowflake, modelled with dbt into a star schema, and

reported in Power BI. The focus is revenue and delivery performance: did orders

arrive when promised? At Coles, I checked incoming deliveries against what was ordered and expected, 

and this project applies the same question to data: did each order arrive complete and on time?



> \*\*Status:\*\* Raw data loaded and verified in Snowflake. dbt project set up and

> connected to Snowflake with key-pair authentication. Staging models are next.



\## Architecture



```

Kaggle CSVs (Olist)

&#x20;  │

&#x20;  ▼

Snowflake RAW schema        (data loaded untouched)

&#x20;  │

&#x20;  ▼

dbt staging models          (clean, rename, cast)   → views    \[in progress]

&#x20;  │

&#x20;  ▼

dbt marts: star schema      (fact + dimensions)     → tables   \[planned]

&#x20;  │

&#x20;  ▼

Power BI dashboard          (revenue, late deliveries)          \[planned]

```



\## Tech stack

\- \*\*Snowflake\*\*: cloud data warehouse

\- \*\*dbt Core\*\* (`dbt-snowflake`): SQL transformations, tests and documentation

\- \*\*Python 3.14\*\*: runs dbt in a virtual environment

\- \*\*Git and GitHub\*\*: version control

\- \*\*Power BI\*\*: dashboard (planned)



\## Data

Source: \[Olist Brazilian E-Commerce Public Dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) on Kaggle.



| Table       | Source file                    | Rows loaded |

|-------------|--------------------------------|-------------|

| orders      | olist\_orders\_dataset.csv       | 99441  |

| order\_items | olist\_order\_items\_dataset.csv  | 112650  |

| customers   | olist\_customers\_dataset.csv    | 99441  |

| products    | olist\_products\_dataset.csv     | 32951  |



Each count was checked against the row count of its CSV file (lines minus the header).



\## Project structure

```

retail-sales-pipeline/

├── README.md

├── .gitignore

└── retail\_pipeline/          # dbt project

&#x20;   ├── dbt\_project.yml

&#x20;   ├── models/

&#x20;   ├── tests/

&#x20;   ├── macros/

&#x20;   ├── seeds/

&#x20;   └── snapshots/

```



\## How it was built



\### 1. Snowflake setup and cost control

\- \*\*Warehouse `RETAIL\_WH`:\*\* XSMALL, with `AUTO\_SUSPEND = 60`, so it only runs (and costs credits) while queries run.

\- \*\*Database `RETAIL\_DB` and schema `RAW`:\*\* hold the untouched source data.

\- \*\*Resource monitor `RETAIL\_RM`:\*\* a 5-credit cap. It notifies at 80% and suspends the warehouse at 100%.



\### 2. Raw data load

\- \*\*CSV file format:\*\* skips the header, handles quoted fields, and treats empty strings as NULL.

\- \*\*Internal stage `raw\_stage`:\*\* the four CSVs were uploaded here through Snowsight.

\- \*\*`COPY INTO`:\*\* loads each file into a table whose columns match the CSV exactly, keeping the dataset's own spelling `lenght`.

\- \*\*`ON\_ERROR = 'ABORT\_STATEMENT'`:\*\* one bad row stops the load, so nothing is ever half-loaded without anyone noticing.



\### 3. dbt connection with key-pair authentication

Snowflake is retiring password-only sign-in, so dbt connects with an RSA key pair:

\- The private key (`.p8`, passphrase-protected) stays on the local machine.

\- Snowflake holds only the public key, set with `ALTER USER ... SET RSA\_PUBLIC\_KEY`.

\- dbt's connection file, `profiles.yml`, lives in `\~/.dbt/`, outside the repo.



\### 4. dbt project setup

\- A Python virtual environment (`.venv`) isolates the project's dependencies.

\- `pip install dbt-snowflake` installs dbt Core and the Snowflake adapter.

\- `dbt init retail\_pipeline` created the project.

\- `dbt debug` confirmed the configuration and the Snowflake connection: \*\*All checks passed\*\*.



\## How to run it (so far)



\*\*Prerequisites:\*\* a Snowflake account, Python 3.10 or later, and Git.



1\. Run the Snowflake setup and raw load SQL (sections 1 and 2 above) in a Snowsight worksheet.

2\. Generate an RSA key pair and assign the public key to your Snowflake user.

3\. Set up Python and dbt:

&#x20;  ```bash

&#x20;  python -m venv .venv

&#x20;  source .venv/Scripts/activate      # Windows (Git Bash)

&#x20;  # source .venv/bin/activate        # macOS / Linux

&#x20;  pip install dbt-snowflake

&#x20;  ```

4\. Create `\~/.dbt/profiles.yml` with a `retail\_pipeline` profile (type `snowflake`,

&#x20;  key-pair authentication, database `RETAIL\_DB`, warehouse `RETAIL\_WH`, schema `ANALYTICS`).

5\. Test the connection:

&#x20;  ```bash

&#x20;  cd retail\_pipeline

&#x20;  dbt debug

&#x20;  ```



\## Design decisions

\- \*\*Raw data is loaded untouched.\*\* All cleaning happens downstream in dbt, so the source can always be reprocessed.

\- \*\*Cost control from day one:\*\* smallest warehouse, auto-suspend after 60 seconds, and a credit cap.

\- \*\*No secrets in the repo:\*\* `profiles.yml`, `.venv/`, `target/`, `logs/` and `\*.p8` are git-ignored.

\- \*\*Key-pair authentication instead of a password:\*\* more secure, and the standard for automated pipelines.



\## What I learned

\- \*\*Snowflake authentication:\*\* password-only sign-in is being retired, so I set up key-pair authentication for dbt.

\- \*\*Case-sensitive usernames:\*\* `ALTER USER` failed with "does not exist" because my username is stored with mixed case. Wrapping it in double quotes (`'"' || CURRENT\_USER() || '"'`) fixed it.

\- \*\*"Invalid public key":\*\* copying the key by hand added line breaks and extra characters. Stripping the header, footer and line breaks with `grep -v | tr -d` fixed it.

\- \*\*Python on Windows:\*\* a Microsoft Store shortcut intercepted the `python` command. Turning off the App execution aliases fixed it.



\## Next steps

\- \[ ] dbt sources and staging models

\- \[ ] Star schema marts (fact table at order-item grain, plus dimensions)

\- \[ ] dbt tests and documentation (lineage graph)

\- \[ ] Incremental loading with a Snowflake Stream and Task

\- \[ ] Power BI dashboard

\- \[ ] Future: orchestration with Airflow, scheduled dbt runs, and data quality alerts

