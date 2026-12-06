{% set roles = ['data analysts', 'data engineer', 'data scientists'] %}

{% for role in roles -%}
SELECT
    search_term,
    COUNT(*) AS postings
FROM {{ ref('stg_job_postings') }}
WHERE search_term = '{{ role | title }}'
GROUP BY search_term
{{ "UNION ALL" if not loop.last }}
{% endfor %}
