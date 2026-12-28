-- 会社の順位表。国・指標・業種の組み合わせごとに 1 行で、値の大きい順に上位 100 社を LIST に持つ。
-- 比べるのは、会社ごとの最新の決算期。その国でいちばん新しい決算期の前 1 年に終わった期だけを並べる。
-- 日本は円、米国は米ドルで報告した会社だけ。金額は換算しない。連結があれば連結、無ければ単体で、
-- 連結か単体か・会計基準・決算期を 1 社ごとに持つ。平均年間給与は提出会社 (単体) の値。
-- 時価総額は決算期末の時点の概算
with company as (
    select
        p.page_key, p.country, p.company_id, p.name, p.name_en, p.ticker, p.industry,
        p.financials[1] as latest,
        -- 最新の決算と同じ期の投資指標だけを使う
        coalesce(
            list_filter(investment_metrics, lambda m: m.period_end = financials[1].period_end)[1].market_cap::double,
            u.market_cap_usd
        ) as market_cap
    from {{ ref('profile_company_pages') }} as p
    left join {{ ref('int_us_filings_company_market_caps') }} as u
        on p.country = 'US' and u.cik = p.company_id and u.period_end = p.financials[1].period_end
    where financials is not null
),

latest as (
    select *
    from company
    where latest.currency = case country when 'JP' then 'JPY' else 'USD' end
    qualify latest.period_end > max(latest.period_end) over (partition by country) - interval 1 year
),

employee as (
    select legal_entity_number, period_end, is_consolidated, number_of_employees
    from {{ ref('stg_edinet_company_financials') }}
    where legal_entity_number is not null
    qualify row_number() over (
        partition by legal_entity_number, period_end, is_consolidated order by submit_date desc
    ) = 1
),

salary as (
    select legal_entity_number, period_end, average_annual_salary
    from {{ ref('stg_edinet_human_capital') }}
    where legal_entity_number is not null
    qualify row_number() over (partition by legal_entity_number, period_end order by submit_date desc) = 1
),

wide as (
    select
        l.page_key, l.country, l.company_id, l.name, l.name_en, l.ticker, l.industry,
        l.latest.period_end as period_end,
        l.latest.is_consolidated as is_consolidated,
        l.latest.accounting_standard as accounting_standard,
        l.latest.currency as currency,
        l.latest.revenue::double as revenue,
        l.latest.operating_income::double as operating_income,
        l.latest.net_income::double as net_income,
        l.latest.total_assets::double as total_assets,
        l.market_cap,
        e.number_of_employees::double as number_of_employees,
        s.average_annual_salary::double as average_annual_salary
    from latest l
    left join employee e
        on l.country = 'JP' and e.legal_entity_number = l.company_id
        and e.period_end = l.latest.period_end and e.is_consolidated = l.latest.is_consolidated
    left join salary s
        on l.country = 'JP' and s.legal_entity_number = l.company_id and s.period_end = l.latest.period_end
),

long as (
    unpivot wide
    on revenue, operating_income, net_income, total_assets, market_cap, number_of_employees, average_annual_salary
    into name metric value value
),

-- 業種を絞らない順位 (industry が NULL) と、業種ごとの順位
scoped as (
    select null::varchar as scope, * from long
    union all
    select industry as scope, * from long where industry is not null
),

ranked as (
    select
        *,
        row_number() over (partition by country, metric, scope order by value desc, page_key) as rank,
        count(*) over (partition by country, metric, scope) as company_count
    from scoped
)

select
    country || '/' || metric || '/' || coalesce(scope, '') as ranking_key,
    country,
    metric,
    scope as industry,
    any_value(currency) as currency,
    any_value(company_count)::bigint as company_count,
    list({
        'rank': rank::integer, 'company_id': company_id, 'name': name, 'name_en': name_en,
        'ticker': ticker, 'industry': industry, 'value': value::bigint,
        'period_end': period_end, 'is_consolidated': is_consolidated,
        'accounting_standard': accounting_standard
    } order by rank) as companies
from ranked
where rank <= 100
group by all
order by ranking_key
