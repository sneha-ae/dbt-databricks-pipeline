# Test policy

## Principles
1. A test must be able to fail for a real reason. A test that always fails
   (or always passes) is noise and gets ignored.
2. Test logic with unit tests, test data with data tests.
3. Severity follows impact: does a failure mean the pipeline is broken, or
   that a row needs a human to look at it?

## Severity
| Severity | Use when | Examples |
|---|---|---|
| error | Broken structure or keys; downstream results would be wrong | unique / not_null on keys, relationships, enforced contracts |
| warn | Suspect data worth reviewing; pipeline is still correct | assert_salaries_sane, job_schedule_type content check |

## Test types
- **Generic tests** (reusable, in YAML): unique, not_null, relationships,
  non_negative (custom, on salary_min / salary_max).
- **Singular tests** (one-off SQL in tests/): assert_salaries_sane flags USD
  yearly salaries where min > max, min < 10,000 or max > 1,000,000.
  Limits are assumptions.
- **dbt_utils.expression_is_true**: model-level check that job_schedule_type
  contains only known schedule words (values come as combinations such as
  "Full-time and Part-time").
- **Unit tests**: salary_to_annual, salary_band boundaries,
  classify_seniority rule order, parse_salary shape.
- **Contracts**: enforced on all four marts, with on_schema_change: fail
  on fct_job_postings.

## Deliberate decisions
- **Source freshness is not configured.** The raw data is a static export
  (latest scrape 2026-06-30), so any threshold would fail permanently.
  In a live pipeline: loaded_at_field: search_time, warn_after 2 days,
  error_after 7 days.
- **No CI.** A passing local dbt build is used as evidence instead.