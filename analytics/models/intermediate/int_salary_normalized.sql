select
    job_id,
    salary_avg,
    salary_period,
    salary_currency,
    {{ salary_to_annual('salary_avg', 'salary_period') }} as salary_avg_annual,
    {{ salary_band(salary_to_annual('salary_avg', 'salary_period')) }} as salary_band
from {{ ref('stg_job_postings') }}