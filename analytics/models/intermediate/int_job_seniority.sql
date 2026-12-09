select
    job_id,
    job_title,
    {{ classify_seniority('job_title') }} as seniority_level
from {{ ref('stg_job_postings') }}