{% macro salary_to_annual(amount, period) %}
    case lower({{ period }})
        when 'year'  then {{ amount }}
        when 'month' then {{ amount }} * 12
        when 'week'  then {{ amount }} * 52
        when 'day'   then {{ amount }} * 260
        when 'hour'  then {{ amount }} * 2080
        else null
    end
{% endmacro %}