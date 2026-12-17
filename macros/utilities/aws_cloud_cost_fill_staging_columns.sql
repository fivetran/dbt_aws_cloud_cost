{#
    Wraps fivetran_utils.fill_staging_columns. File connectors can land empty CSV fields
    as '' in string columns, which fails the numeric casts downstream. When a source
    column is stored as a string but its staging datatype is numeric, empty strings are
    turned into NULL and the value is cast to that datatype. Every other column, including
    numeric columns that are already typed, goes through fill_staging_columns unchanged.
#}
{% macro aws_cloud_cost_fill_staging_columns(source_columns, staging_columns) %}

{%- set numeric_types = [dbt.type_float(), dbt.type_int(), dbt.type_numeric(), dbt.type_bigint()] | map('lower') | list -%}
{%- set using_source_casing = var('fivetran_using_source_casing', false) -%}
{%- set source_by_name = {} -%}
{%- for col in source_columns -%}
    {%- do source_by_name.update({col.name | lower: col}) -%}
{%- endfor -%}

{%- for column in staging_columns %}
    {%- set source_column = source_by_name.get(column.name | lower) -%}
    {%- if source_column and source_column.is_string() and (column.datatype | lower) in numeric_types %}
        {%- set column_alias = column.alias if 'alias' in column else column.name %}
        {%- if using_source_casing %}
            {%- set column_ref = adapter.quote(column.name) %}
            {%- set column_alias = adapter.quote(column_alias | upper if target.type == 'snowflake' else column_alias) %}
        {%- else %}
            {%- set column_ref = fivetran_utils.quote_column(column) %}
            {%- set column_alias = column.alias if 'alias' in column else fivetran_utils.quote_column(column) %}
        {%- endif %}
        cast(nullif(trim({{ column_ref }}), '') as {{ column.datatype }}) as {{ column_alias }}
    {%- else %}
        {{ fivetran_utils.fill_staging_columns(source_columns, [column]) }}
    {%- endif %}{{ ',' if not loop.last }}
{%- endfor %}

{%- endmacro %}
