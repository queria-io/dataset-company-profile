with company as (
    select *
    from {{ ref('profile_companies') }}
    where city_code is not null
),

company_summary as (
    select
        prefecture_code,
        min(prefecture) as prefecture,
        city_code,
        min(local_government_code) as local_government_code,
        min(city_and_county) as city_and_county,
        count(*) as company_count,
        count(*) filter (where is_listed) as listed_company_count,
        median(average_annual_salary) filter (
            where is_listed and average_annual_salary is not null
        ) as listed_average_annual_salary_median
    from company
    group by prefecture_code, city_code
),

funds_summary as (
    select
        c.city_code,
        count(*) filter (where f.fund_type = 'subsidy') as subsidy_count,
        count(f.amount) filter (where f.fund_type = 'subsidy') as subsidy_amount_count,
        sum(f.amount) filter (where f.fund_type = 'subsidy') as subsidy_total_amount,
        sum(f.amount) filter (where f.fund_type = 'procurement') as procurement_total_amount,
        max(f.event_date) as public_funds_as_of
    from company c
    join {{ ref('profile_public_funds') }} f using (legal_entity_number)
    group by c.city_code
),

history_summary as (
    select
        prefecture_code || city_code as city_code,
        count(distinct legal_entity_number) filter (
            where process = '01'
              and assignment_date between current_date - interval '1 year' and current_date
        ) as new_company_count_last_year,
        count(distinct legal_entity_number) filter (
            where process = '21'
              and close_date between current_date - interval '1 year' and current_date
        ) as closed_company_count_last_year
    from {{ ref('stg_houjin_bangou_history') }}
    where prefecture_code is not null and city_code is not null
    group by prefecture_code, city_code
)

select
    c.prefecture_code,
    c.prefecture,
    c.city_code,
    c.local_government_code,
    c.city_and_county,
    c.company_count,
    c.listed_company_count,
    c.listed_average_annual_salary_median,
    case
        when f.city_code is null or f.subsidy_count = 0 then 0
        when f.subsidy_count = f.subsidy_amount_count then f.subsidy_total_amount
    end as subsidy_total_amount,
    coalesce(f.procurement_total_amount, 0) as procurement_total_amount,
    coalesce(h.new_company_count_last_year, 0) as new_company_count_last_year,
    coalesce(h.closed_company_count_last_year, 0) as closed_company_count_last_year,
    cast(current_date - interval '1 year' as date) as period_start,
    current_date as period_end,
    f.public_funds_as_of,
    'company_profile.profile.company' as company_source,
    'company_profile.profile.public_funds' as public_funds_source,
    'houjin_bangou.main.mart_houjin_bangou_history' as company_history_source
from company_summary c
left join funds_summary f using (city_code)
left join history_summary h using (city_code)
order by c.city_code
