with jobs as (
    select
        job_id,
        cast(date_trunc('month', search_date) as date) as job_month,
        coalesce({{ classify_seniority('job_title') }}, 'Unknown') as seniority_level,
        coalesce(job_work_from_home, false) as is_remote,
        case
            when salary_currency = 'USD'
            then cast({{ salary_to_annual('salary_avg', 'salary_period') }} as double)
        end as salary_annual
    from {{ ref('fct_job_postings') }}
),

job_skills as (
    select distinct job_id, skill_id
    from {{ ref('bridge_job_skills') }}
),

skills as (
    select skill_id, display_name
    from {{ ref('dim_skill') }}
)

select
    s.skill_id,
    s.display_name,
    j.job_month,
    j.seniority_level,
    count(distinct j.job_id) as postings,
    count(distinct case when j.salary_annual is not null then j.job_id end) as postings_with_salary,
    cast(
        100.0 * count(distinct case when j.salary_annual is not null then j.job_id end)
        / count(distinct j.job_id) as double
    ) as salary_coverage_pct,
    cast(median(j.salary_annual) as double) as median_salary_annual,
    cast(sum(j.salary_annual) as double) as salary_sum,
    count(distinct case when j.is_remote then j.job_id end) as remote_postings,
    count(distinct case when j.salary_annual is not null then j.job_id end) >= 30 as has_enough_salary_sample
from job_skills
inner join jobs j using (job_id)
inner join skills s using (skill_id)
group by s.skill_id, s.display_name, j.job_month, j.seniority_level