-- 会社の ID の対応表。1 行が、会社 (国と、その国の会社の ID) と、その会社を指す別の ID 1 つの組
with wikidata_id as (
    select id as wikidata_id, property, value from {{ ref('stg_wikidata_external_ids') }}
),

-- Wikidata の項目と会社は、1 対 1 に決まる組だけを使う
jp_wikidata as (
    select value as company_id, wikidata_id
    from wikidata_id
    where property = 'P3225'
    qualify count(*) over (partition by value) = 1 and count(*) over (partition by wikidata_id) = 1
),

us_wikidata as (
    select lpad(value, 10, '0') as company_id, wikidata_id
    from wikidata_id
    where property = 'P5531'
    qualify count(*) over (partition by value) = 1 and count(*) over (partition by wikidata_id) = 1
),

company_wikidata as (
    select 'JP' as country, company_id, wikidata_id from jp_wikidata
    union all
    select 'US', company_id, wikidata_id from us_wikidata
),

identifier as (
    select 'JP' as country, legal_entity_number as company_id, 'jp.edinet_code' as id_type, edinet_code as id_value,
        'edinet' as source
    from {{ ref('stg_edinet_companies') }}
    where legal_entity_number is not null
    union all
    select 'JP', legal_entity_number, 'jp.securities_code', securities_code, 'edinet'
    from {{ ref('profile_companies') }}
    where securities_code is not null
    union all
    select 'US', cik, 'us.ticker', unnest(tickers), 'us_filings'
    from {{ ref('stg_us_filings_companies') }}
    union all
    select 'US', cik, 'lei', lei, 'us_filings'
    from {{ ref('stg_us_filings_companies') }}
    union all
    select 'US', cik, 'us.ein', ein, 'us_filings'
    from {{ ref('stg_us_filings_companies') }}
    union all
    select country, company_id, 'wikidata', wikidata_id, 'wikidata'
    from company_wikidata
    union all
    select c.country, c.company_id, 'lei', w.value, 'wikidata'
    from company_wikidata as c
    inner join wikidata_id as w on w.wikidata_id = c.wikidata_id and w.property = 'P1278'
    union all
    select c.country, c.company_id, 'isin', w.value, 'wikidata'
    from company_wikidata as c
    inner join wikidata_id as w on w.wikidata_id = c.wikidata_id and w.property = 'P946'
    union all
    select 'JP', j.company_id, 'us.cik', u.company_id, 'wikidata'
    from jp_wikidata as j
    inner join us_wikidata as u using (wikidata_id)
    union all
    select 'US', u.company_id, 'jp.legal_entity', j.company_id, 'wikidata'
    from jp_wikidata as j
    inner join us_wikidata as u using (wikidata_id)
)

select
    country,
    -- company_id の種類。種類の名前は 国.型
    case country when 'JP' then 'jp.legal_entity' when 'US' then 'us.cik' end as company_id_type,
    company_id,
    id_type,
    id_value,
    -- 同じ組が複数の出典にあるときは、開示の出典を優先する
    min(source) as source
from identifier
where company_id is not null and id_value is not null and id_value <> ''
group by country, company_id, id_type, id_value
order by country, company_id, id_type, id_value
