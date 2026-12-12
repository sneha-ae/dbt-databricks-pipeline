{{ config(severity='warn') }}

select
    job_id,
    job_title,
    salary_min,
    salary_max,
    salary_period,
    salary_currency
from {{ ref('stg_job_postings') }}
where salary_currency = 'USD'
  and salary_period = 'year'
  and (
        salary_min > salary_max
        or salary_min < 10000
        or salary_max >= 1000000
      )