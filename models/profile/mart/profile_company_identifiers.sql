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

gleif_entity as (
    select lei, legal_entity_number, jurisdiction_code from {{ ref('stg_gleif_entities') }}
),

-- LEI の登録に書かれた登記の番号で決まる対応。日本は法人番号、米国は EDGAR (RA000665) の CIK
gleif_lei as (
    select 'JP' as country, h.legal_entity_number as company_id, g.lei
    from gleif_entity as g
    inner join {{ ref('stg_houjin_bangou') }} as h using (legal_entity_number)
    union
    select 'US', c.cik, g.lei
    from {{ ref('stg_gleif_registration_numbers') }} as r
    inner join gleif_entity as g using (lei)
    inner join {{ ref('stg_us_filings_companies') }} as c on c.cik = lpad(r.registration_number, 10, '0')
    where r.registration_authority_code = 'RA000665' and regexp_full_match(r.registration_number, '[0-9]{1,10}')
),

-- 届出と Wikidata の LEI は、GLEIF に登録があり、登記の番号でどの会社にも決まらないものだけで補う。
-- 日本の会社には、日本の法律で設立された登録だけを付ける (海外の子会社の LEI を除く)
other_lei as (
    select 'US' as country, cik as company_id, lei, 'us_filings' as source
    from {{ ref('stg_us_filings_companies') }}
    union all
    select c.country, c.company_id, w.value, 'wikidata'
    from company_wikidata as c
    inner join wikidata_id as w on w.wikidata_id = c.wikidata_id and w.property = 'P1278'
),

supplementary_lei as (
    select o.*
    from other_lei as o
    inner join gleif_entity as g using (lei)
    where (o.country <> 'JP' or (g.jurisdiction_code = 'JP' and g.legal_entity_number is null))
        and not exists (select 1 from gleif_lei as l where l.country = o.country and l.company_id = o.company_id)
        and not exists (select 1 from gleif_lei as l where l.country = o.country and l.lei = o.lei)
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
    select country, company_id, 'lei', lei, 'gleif'
    from gleif_lei
    union all
    select country, company_id, 'lei', lei, source
    from supplementary_lei
    union all
    select 'US', cik, 'us.ein', ein, 'us_filings'
    from {{ ref('stg_us_filings_companies') }}
    -- 番号が無いときに届出に書かれる埋め草 (00 で始まる値と、同じ数字の並び) を除く
    where ein not like '00%' and rtrim(ein, left(ein, 1)) <> ''
    union all
    select country, company_id, 'wikidata', wikidata_id, 'wikidata'
    from company_wikidata
    union all
    select c.country, c.company_id, 'isin', w.value, 'wikidata'
    from company_wikidata as c
    inner join wikidata_id as w on w.wikidata_id = c.wikidata_id and w.property = 'P946'
    union all
    select c.country, c.company_id, 'ror', w.value, 'wikidata'
    from company_wikidata as c
    inner join wikidata_id as w on w.wikidata_id = c.wikidata_id and w.property = 'P6782'
    union all
    select 'JP', j.company_id, 'us.cik', u.company_id, 'wikidata'
    from jp_wikidata as j
    inner join us_wikidata as u using (wikidata_id)
    union all
    select 'US', u.company_id, 'jp.legal_entity_number', j.company_id, 'wikidata'
    from jp_wikidata as j
    inner join us_wikidata as u using (wikidata_id)
)

select
    country,
    -- company_id の種類。名前は、国ごとの番号なら 国.番号の名前
    case country when 'JP' then 'jp.legal_entity_number' when 'US' then 'us.cik' end as company_id_type,
    company_id,
    id_type,
    id_value,
    -- 同じ組が複数の出典にあるときは、開示の出典を優先する
    min(source) as source
from identifier
where company_id is not null and id_value is not null and id_value <> ''
group by country, company_id, id_type, id_value
order by country, company_id, id_type, id_value
