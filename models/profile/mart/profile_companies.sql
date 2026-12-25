with edinet_company as (
    select *
    from {{ ref('stg_edinet_companies') }}
    where legal_entity_number is not null
    qualify row_number() over (
        partition by legal_entity_number
        order by (listing_status = '上場') desc, edinet_code
    ) = 1
),

josei_company as (
    select *
    from {{ ref('stg_positive_ryouritsu_company') }}
    where legal_entity_number is not null
    qualify row_number() over (
        partition by legal_entity_number
        order by last_updated desc nulls last, company_name
    ) = 1
),

-- 最新の決算期の売上高。訂正有報があれば最後に提出された値を使う
net_sales as (
    select legal_entity_number, period_end, revenue, is_consolidated, document_id
    from {{ ref('stg_edinet_financial_history') }}
    where legal_entity_number is not null and revenue is not null
    qualify row_number() over (
        partition by legal_entity_number
        order by period_end desc, disclosed_at desc, document_id desc
    ) = 1
),

human_capital as (
    select *
    from {{ ref('stg_edinet_human_capital') }}
    where legal_entity_number is not null
    qualify row_number() over (
        partition by legal_entity_number
        order by period_end desc nulls last, submit_date desc nulls last, document_id desc
    ) = 1
),

subsidy as (
    select
        legal_entity_number,
        count(*) as subsidy_count,
        case
            when count(amount) = count(*) then sum(amount)::bigint
        end as subsidy_total_amount,
        max(certification_date) as subsidy_as_of
    from {{ ref('stg_gbizinfo_subsidy') }}
    where legal_entity_number is not null
    group by legal_entity_number
),

procurement as (
    select
        legal_entity_number,
        count(*) as procurement_count,
        sum(award_price) as procurement_total_amount,
        max(award_date) as procurement_as_of
    from {{ ref('stg_p_portal_procurement_award') }}
    where legal_entity_number is not null
    group by legal_entity_number
)

select
    -- 法人番号から 1 件を引くときに読むファイル (法人番号の下 3 桁ごとに分けて書く。dbt_project.yml)
    right(h.legal_entity_number, 3) as shard,
    h.legal_entity_number,
    h.name,
    h.kind as company_kind_code,
    case h.kind
        when '101' then '国の機関'
        when '201' then '地方公共団体'
        when '301' then '株式会社'
        when '302' then '有限会社'
        when '303' then '合名会社'
        when '304' then '合資会社'
        when '305' then '合同会社'
        when '399' then 'その他の設立登記法人'
        when '401' then '外国会社等'
        when '499' then 'その他'
    end as company_kind,
    h.prefecture_code,
    h.prefecture,
    h.city_code,
    h.local_government_code,
    h.city_and_county,
    h.assignment_date,
    'houjin_bangou.legal_entities.legal_entity_numbers' as base_source,
    h.update_date as base_as_of,

    g.capital_stock,
    if(g.capital_stock is not null, 'gbizinfo.corporate_activities.companies', null) as capital_stock_source,
    cast(null as date) as capital_stock_as_of,
    g.employee_number,
    if(g.employee_number is not null, 'gbizinfo.corporate_activities.companies', null) as employee_number_source,
    cast(null as date) as employee_number_as_of,
    g.date_of_establishment as establishment_date,
    coalesce(year(g.date_of_establishment), g.founding_year) as establishment_year,
    if(
        g.date_of_establishment is not null or g.founding_year is not null,
        'gbizinfo.corporate_activities.companies',
        null
    ) as establishment_source,
    cast(null as date) as establishment_as_of,
    coalesce(e.industry, m.industry, g.business_items) as industry,
    case
        when e.industry is not null then 'edinet.filings.companies'
        when m.industry is not null then 'positive_ryouritsu.josei_katsuyaku.company'
        when g.business_items is not null then 'gbizinfo.corporate_activities.companies'
    end as industry_source,
    if(
        e.industry is not null,
        'https://disclosure2dl.edinet-fsa.go.jp/searchdocument/codelist/Edinetcode.zip',
        null
    ) as industry_source_url,
    if(e.industry is null and m.industry is not null, m.last_updated, null) as industry_as_of,

    case
        when e.listing_status is not null then e.listing_status = '上場'
        else m.market_segment is not null
    end as is_listed,
    coalesce(e.listing_status, if(m.market_segment is not null, '上場', null)) as listing_status,
    case
        when e.listing_status = '非上場' then null
        else m.market_segment
    end as market_segment,
    if(
        e.listing_status is distinct from '非上場' and m.market_segment is not null,
        'positive_ryouritsu.josei_katsuyaku.company',
        null
    ) as market_segment_source,
    if(
        e.listing_status is distinct from '非上場' and m.market_segment is not null,
        m.last_updated,
        null
    ) as market_segment_as_of,
    case
        when e.listing_status = '非上場' then null
        when e.securities_code is not null then e.securities_code
        else m.securities_code
    end as securities_code,
    case
        when e.listing_status = '非上場' then null
        when e.securities_code is not null then 'edinet.filings.companies'
        when e.listing_status is distinct from '非上場' and m.securities_code is not null
            then 'positive_ryouritsu.josei_katsuyaku.company'
    end as securities_code_source,
    if(
        e.listing_status is distinct from '非上場' and e.securities_code is not null,
        'https://disclosure2dl.edinet-fsa.go.jp/searchdocument/codelist/Edinetcode.zip',
        null
    ) as securities_code_source_url,
    if(
        e.securities_code is null
            and e.listing_status is distinct from '非上場'
            and m.securities_code is not null,
        m.last_updated,
        null
    ) as securities_code_as_of,
    case
        when e.listing_status is not null then 'edinet.filings.companies'
        when m.market_segment is not null then 'positive_ryouritsu.josei_katsuyaku.company'
    end as listing_source,
    if(
        e.listing_status is not null,
        'https://disclosure2dl.edinet-fsa.go.jp/searchdocument/codelist/Edinetcode.zip',
        null
    ) as listing_source_url,
    if(e.listing_status is null and m.market_segment is not null, m.last_updated, null) as listing_as_of,

    coalesce(b.revenue, cast(g.latest_net_sales as decimal(38, 4))) as latest_net_sales,
    case
        when b.revenue is not null then cast(b.period_end as varchar)
        when g.latest_net_sales is not null then g.latest_fiscal_year
    end as latest_net_sales_period,
    case
        when b.revenue is not null then b.is_consolidated
        when g.latest_net_sales is not null then false
    end as latest_net_sales_is_consolidated,
    case
        when b.revenue is not null then 'edinet.filings.company_financial_history'
        when g.latest_net_sales is not null then 'gbizinfo.corporate_activities.companies'
    end as latest_net_sales_source,
    if(b.revenue is not null, b.document_id, null) as latest_net_sales_source_id,
    if(
        b.revenue is not null,
        'https://disclosure2.edinet-fsa.go.jp/WZEK0040.aspx?' || b.document_id,
        null
    ) as latest_net_sales_source_url,

    hc.average_annual_salary,
    if(hc.average_annual_salary is not null, 'edinet.filings.human_capital', null) as average_annual_salary_source,
    if(hc.average_annual_salary is not null, hc.document_id, null) as average_annual_salary_source_id,
    if(
        hc.average_annual_salary is not null,
        'https://disclosure2.edinet-fsa.go.jp/WZEK0040.aspx?' || hc.document_id,
        null
    ) as average_annual_salary_source_url,
    if(hc.average_annual_salary is not null, hc.period_end, null) as average_annual_salary_as_of,
    coalesce(hc.average_age, g.avg_age) as average_age,
    case
        when hc.average_age is not null then 'edinet.filings.human_capital'
        when g.avg_age is not null then 'gbizinfo.corporate_activities.companies'
    end as average_age_source,
    if(hc.average_age is not null, hc.document_id, null) as average_age_source_id,
    if(
        hc.average_age is not null,
        'https://disclosure2.edinet-fsa.go.jp/WZEK0040.aspx?' || hc.document_id,
        null
    ) as average_age_source_url,
    if(hc.average_age is not null, hc.period_end, null) as average_age_as_of,
    coalesce(
        100.0 * hc.female_manager_ratio,
        m.women_in_management_pct,
        w.female_manager_ratio
    ) as female_manager_ratio,
    case
        when hc.female_manager_ratio is not null then 'edinet.filings.human_capital'
        when m.women_in_management_pct is not null then 'positive_ryouritsu.josei_katsuyaku.company'
        when w.female_manager_ratio is not null then 'gbizinfo.corporate_activities.workplaces'
    end as female_manager_ratio_source,
    if(hc.female_manager_ratio is not null, hc.document_id, null) as female_manager_ratio_source_id,
    if(
        hc.female_manager_ratio is not null,
        'https://disclosure2.edinet-fsa.go.jp/WZEK0040.aspx?' || hc.document_id,
        null
    ) as female_manager_ratio_source_url,
    case
        when hc.female_manager_ratio is not null then hc.period_end
        when m.women_in_management_pct is not null then m.last_updated
    end as female_manager_ratio_as_of,

    coalesce(s.subsidy_count, 0) as subsidy_count,
    case
        when s.subsidy_count is null then 0
        else s.subsidy_total_amount
    end as subsidy_total_amount,
    'gbizinfo.corporate_activities.subsidies' as subsidy_source,
    s.subsidy_as_of,
    coalesce(p.procurement_count, 0) as procurement_count,
    coalesce(p.procurement_total_amount, 0) as procurement_total_amount,
    'p_portal.main.procurement_award' as procurement_source,
    p.procurement_as_of
from {{ ref('stg_houjin_bangou') }} h
left join {{ ref('stg_gbizinfo_company') }} g using (legal_entity_number)
left join {{ ref('stg_gbizinfo_workplace') }} w using (legal_entity_number)
left join edinet_company e using (legal_entity_number)
left join josei_company m using (legal_entity_number)
left join net_sales b using (legal_entity_number)
left join human_capital hc using (legal_entity_number)
left join subsidy s using (legal_entity_number)
left join procurement p using (legal_entity_number)
order by h.legal_entity_number
