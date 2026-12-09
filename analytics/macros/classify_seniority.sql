{% macro classify_seniority(job_title) %}
    case
        when {{ job_title }} is null then null
        when lower({{ job_title }}) rlike '\\b(intern|internship|trainee|apprentice)\\b' then 'Intern'
        when lower({{ job_title }}) rlike '\\b(director|vp|vice president|head of|chief)\\b' then 'Executive'
        when lower({{ job_title }}) rlike '\\b(junior|jr|entry[ -]level|associate)\\b' then 'Junior'
        when lower({{ job_title }}) rlike '\\b(principal|staff|distinguished)\\b' then 'Principal'
        when lower({{ job_title }}) rlike '\\b(lead|manager|supervisor)\\b' then 'Lead'
        when lower({{ job_title }}) rlike '\\b(senior|sr|iii|iv)\\b' then 'Senior'
        else 'Mid'
    end
{% endmacro %}