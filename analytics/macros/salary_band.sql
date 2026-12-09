{% macro salary_band(annual_amount) %}
    case
        when {{ annual_amount }} is null then null
        when {{ annual_amount }} < 60000  then '1. Under 60K'
        when {{ annual_amount }} < 100000 then '2. 60K-100K'
        when {{ annual_amount }} < 150000 then '3. 100K-150K'
        when {{ annual_amount }} < 200000 then '4. 150K-200K'
        else '5. 200K+'
    end
{% endmacro %}