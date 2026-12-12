# Data Skills: Demand vs Pay

Jobs that list Kafka pay about $54K more per year, on average, than jobs that list Excel ($154,913 vs $101,090, USD salaries only). Is that the skill, or just seniority?

Short answer: both. Kafka jobs are more senior, but even at the same seniority level, Kafka still pays $25K to $46K more than Excel across five of the six levels with enough data.

This dbt + Databricks project turns 491,140 data job postings (July 2025 to June 2026) into checked skill and salary numbers. Built with dbt 2.0.13, Databricks and Delta Lake.


## Key findings

![Dashboard](analytics/docs/images/dashboard.png)

These describe the 491,140 postings in this dataset, not the whole market. Pay figures use the 76,942 jobs (about 1 in 6) that list a USD salary. The overall average is about $135K a year.

- **The most requested skills are not the best paid.** SQL (270,017 postings) and Python (269,380) pay close to average: +1.9% and +5.7%.
- **Pipeline skills pay more:** Kafka +14.8%, Java +13.7%, Spark +12.0%. **BI and spreadsheet skills pay less:** Tableau -7.7%, Power BI -11.8%, Excel -25.1%.
- **Seniority explains part of the gap.** 61.4% of Kafka postings are Senior level or above, against 24.0% for Excel. Seniority is inferred from job titles, and "Mid" is the default when no seniority word appears.

### Why $54K and $25K to $46K are different numbers

The $54K difference is the raw gap between two averages: all Kafka postings compared with all Excel postings. Since these groups differ in seniority, the overall gap reflects both the skill and the seniority mix.

 Comparing Kafka and Excel postings within the same seniority level removes most of that difference in seniority composition. The gap remains between $25K and $46K across five of the six levels, while narrowing to $3K at the Junior level. These individual gaps are not expected to add up to $54K. Employer, location, and role are still not controlled.
 

Average pay, Kafka vs Excel (postings with a listed salary in brackets):

| Seniority level | Kafka | Excel | Gap |
|---|---|---|---|
| Junior | $72K (364) | $69K (659) | $3K |
| Mid | $139K (2,773) | $93K (5,723) | $46K |
| Senior | $156K (3,515) | $123K (1,492) | $33K |
| Lead | $179K (1,310) | $151K (657) | $28K |
| Principal | $190K (915) | $165K (196) | $25K |
| Executive | $236K (109) | $192K (126) | $44K |

Intern is left out because it has only 24 Kafka postings.

Source: [`mart_skill_demand.sql`](analytics/models/marts/mart_skill_demand.sql)

## Three problems found while building

**1. A seniority rule in the wrong order.** Writing the unit test for the classifier showed that "Associate Director" would be labelled Junior, because the weak word "associate" was checked before "director". I moved the Executive rule above Junior, and the test now locks the order. A second test row, "Internal Tools Analyst", proves the word boundary, so "intern" cannot match inside "internal".
Files: [`classify_seniority.sql`](analytics/macros/classify_seniority.sql), [`intermediate.yml`](analytics/models/intermediate/intermediate.yml)

**2. A sanity test that fired on normal pay, then missed real errors.** The first version flagged every USD yearly salary of 100K or more, which is normal pay, so the warning meant nothing. I rewrote it to flag suspicious values: minimum above maximum, below 10K, or an upper bound at or above 1M. A later check showed it used `>` and missed postings with a ceiling of exactly 1,000,000. With `>=` it now flags 27 of them, for example "75K–1M a year" on an internship. Nothing filters them out of the averages, so the test warns for review instead of failing the build.
File: [`assert_salaries_sane.sql`](analytics/tests/assert_salaries_sane.sql)

**3. Schedule types that broke a strict list.** The data has 18 schedule values: four single, one null and 13 combined, such as "Full-time and Part-time", sometimes in reverse order. A fixed `accepted_values` list failed on valid data. I replaced it with a check that strips the known words and flags anything left over.
File: [`staging.yml`](analytics/models/staging/staging.yml)

## Architecture

```mermaid
flowchart TB
    SRC["Job postings files<br/>public dataset"]
    RAW[("Raw tables<br/>raw.jobs.raw_job_postings<br/>raw.jobs.raw_job_skills")]

    subgraph DBT["dbt on Databricks"]
        direction TB
        STG["Staging<br/>stg_job_postings<br/>stg_job_skills"]
        INT["Intermediate<br/>int_skill_observations<br/>int_salary_normalized<br/>int_job_seniority"]
        MART["Marts<br/>fct_job_postings<br/>dim_company<br/>dim_skill<br/>bridge_job_skills<br/>mart_skill_demand"]
        SEED["Seed<br/>skill_categories"]
        STG --> INT --> MART
        SEED --> MART
    end

    DASH["Dashboard<br/>Databricks AI/BI"]

    SRC -->|"scripts/load_raw.py"| RAW --> STG
    MART --> DASH

    classDef store stroke-width:2px
    class RAW store
```

Staging cleans the raw tables, intermediate holds reusable logic, and marts are the tables the dashboard reads.
The diagram shows layers, not every dependency. The lineage below shows the real ones for the mart.

![Lineage](analytics/docs/images/lineage.png)

`mart_skill_demand` reads the fact table, the bridge and the skill dimension. `dim_company`, `int_salary_normalized` and `int_job_seniority` are not ancestors of the mart, so they do not appear. Staging reads two raw tables in the `raw` catalog, schema `jobs`, loaded by [`scripts/load_raw.py`](scripts/load_raw.py) and declared in [`sources.yml`](analytics/models/sources.yml). dbt builds into `dev.staging`, `dev.intermediate` and `dev.marts`, plus a schema for the seed.

## How it works

### Salary normalisation

Salary text such as "40K–1M a year" becomes one yearly USD number. Code: [`parse_salary.sql`](analytics/macros/parse_salary.sql), [`salary_to_annual.sql`](analytics/macros/salary_to_annual.sql).

1. **Parse the range.** Split on the dash. The first part is the lower bound and the last part is the upper bound, so a single value is its own range. Commas are removed, `K` multiplies by 1,000 and `M` by 1,000,000.
2. **Take the midpoint.** `salary_avg` is (lower + upper) / 2.
3. **Read period and currency.** The period (year, month, week, day, hour) comes from the end of the text. The currency is the leading symbol or code, and no marker means USD.
4. **Convert to yearly.** Year x1, month x12, week x52, day x260, hour x2080. Any other period gives null.

This fixes the time unit, not the currency, so only USD salaries with a known period enter the pay figures. None of the 76,942 rows has a yearly midpoint above $1M or below $10K.

### Incremental fact table

`fct_job_postings` has one row per job. Staging keeps every scrape (685,695 rows), and the fact table keeps the latest one for each job (491,140 rows). Source: [`fct_job_postings.sql`](analytics/models/marts/fct_job_postings.sql)

- **Strategy:** incremental `merge` on `job_id`. Within each job, the newest `searched_at` wins.
- **Refresh:** the first run builds everything. Later runs read staging rows with `search_date` on or after the latest date in the table and merge them. The `>=` reprocesses the latest day, so a partly loaded day is completed next run.
- **Schema changes:** a changed column fails the run, through the enforced contract and `on_schema_change: fail`.
- **Rebuild:** `dbt build --select fct_job_postings --full-refresh`. Run it after backfilling rows older than the table's latest date.

### Design decisions

- **Distinct jobs, not rows.** A posting can list a skill two ways ("spark" and "pyspark"), so counting rows would count the job twice.
- **Averages across slices.** Medians cannot be recombined across months or seniority levels, so the mart also keeps `salary_sum` and `postings_with_salary`, plus `salary_coverage_pct` and `has_enough_salary_sample` (30 or more postings with pay).
- **New logic in separate views.** A new column in the contracted fact table would force a contract change and a full refresh, so small views keep the macros easy to test.
- **Skipped on purpose:** SCD2 snapshots, surrogate keys, CI and source freshness. The keys are already unique and not null, and the data is a fixed export ending 2026-06-30, so a freshness check would warn on every run.

## Quality checks

![dbt build](analytics/docs/images/build.png)

A full build runs 38 items: 10 models, 1 seed, 23 tests and 4 unit tests. 37 pass, and 1 is a deliberate warning, explained in problem 2 above. The full policy is in [`test_policy.md`](analytics/docs/test_policy.md).

## What I added to the base pipeline

- **Macros with unit tests:** [`salary_to_annual`](analytics/macros/salary_to_annual.sql), [`salary_band`](analytics/macros/salary_band.sql) and [`classify_seniority`](analytics/macros/classify_seniority.sql), with three new unit tests beside the existing salary-parsing test.
- **Contracts and access levels:** enforced contracts on all five marts ([`marts.yml`](analytics/models/marts/marts.yml)), marts public and intermediate models protected ([`dbt_project.yml`](analytics/dbt_project.yml)), and `on_schema_change: fail` on the fact table.
- **Test rework:** a rewritten salary sanity test, a content check for schedule types, and a written [test policy](analytics/docs/test_policy.md).
- **[`mart_skill_demand`](analytics/models/marts/mart_skill_demand.sql):** skill, month and seniority level, counting distinct jobs.
- **Dashboard and analysis:** the Databricks AI/BI dashboard and the skills-versus-pay findings.

## Limitations

- **Coverage.** One scraped collection of postings, July 2025 to June 2026. It is not the whole market.
- **Salary reporting.** Only about 1 in 6 postings lists a salary, and those may differ from the rest.
- **Observational data.** Results show association, not cause. Skills overlap on the same job, and seniority is inferred from titles.
- **Time axis.** The month is the month a job was last scraped, not posted. Postings dip from February to April 2026, and the cause was not investigated.

## Why this stack

dbt keeps the logic in version-controlled SQL with tests, contracts, unit tests and lineage built in. Databricks gives shared catalogs and AI/BI dashboards on the same tables, and Delta Lake supplies the `MERGE` the incremental fact table needs. My [earlier project](https://github.com/sneha-ae/dbt-duckdb-pipeline) used DuckDB, which suits one machine and one file.

## Run it yourself

| Tool | Version |
|---|---|
| dbt | 2.0.13 (no separate adapter package installed) |
| Python | 3.15.2, managed with `uv` (lock file: `uv.lock`) |
| dbt_utils | `>=1.0.0, <2.0.0` (locked in `analytics/package-lock.yml`) |
| Platform | Databricks Free Edition, serverless SQL warehouse |

Prerequisites: a Databricks workspace with the raw job postings loaded into a `raw` catalog (see `scripts/load_raw.py`), and a skill taxonomy file at `analytics/seeds/skill_categories.csv` with the columns `skill_id`, `display_name`, `category` and `subcategory`. The file is not included in this repository.

Add a `databricks` profile to `~/.dbt/profiles.yml` with your own host, HTTP path and token. Keep it out of Git.

```
uv sync
cd analytics
dbt deps
dbt debug
dbt build
```

`dbt build` should end with 38 total: 37 success and 1 warning.

## Project layout

```
.
├── analytics/
│   ├── dbt_project.yml
│   ├── models/        # staging, intermediate, marts
│   ├── macros/        # salary_to_annual, salary_band, classify_seniority, ...
│   ├── tests/         # singular and custom generic tests
│   ├── seeds/         # skill taxonomy (not included)
│   └── docs/          # test policy and README images
└── scripts/           # load_raw.py
```

---

*Built on the base pipeline from Luke Barousse's dbt course [GitHub](https://github.com/lukebarousse/dbt_Analytics_Engineering_Course), 
Data: job postings scraped by Luke Barousse's datanerd.tech pipeline, from the same course. Raw data is not included in this repo.*

I'm Sneha, My [LinkedIn](https://www.linkedin.com/in/YOUR-HANDLE)