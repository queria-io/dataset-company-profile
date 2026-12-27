-- 会社 1 社のページに出す項目を、1 社 1 行にまとめる。国と、その国の会社の ID で引く。
-- 日本は上場企業と、国の事業からお金を受け取った法人。米国はティッカーのある SEC の提出者。
-- 繰り返しの項目 (決算・大株主など) は新しい順か金額の大きい順に並べた LIST で、件数と合計は別の列に持つ。
-- 金額は報告された通貨のままで、換算しない
with latest_review as (
    select max(review_year) as review_year from {{ ref('stg_rssystem_block_flows') }}
),

-- 国から直接お金を受けたブロック。府省庁からの支出があり、ほかのブロックからの支払いが無いもの
block_route as (
    select
        project_id,
        payee_block_number as block_number,
        bool_or(from_ministry) and count(payer_block_number) = 0 as is_direct
    from {{ ref('stg_rssystem_block_flows') }}
    where review_year = (select review_year from latest_review)
    group by all
),

payment as (
    select e.project_id, e.legal_entity_number, e.amount, r.is_direct
    from {{ ref('stg_rssystem_expenditures') }} e
    inner join block_route r using (project_id, block_number)
    where e.review_year = (select review_year from latest_review)
      and e.amount > 0
      and e.legal_entity_number is not null
),

-- 直接の支出の合計が予算と執行額の 3 倍を超える事業。金額の桁の誤りが疑われるので合計に入れない
excluded_project as (
    select d.project_id
    from (
        select e.project_id, sum(e.amount) as direct_amount
        from {{ ref('stg_rssystem_expenditures') }} e
        inner join block_route r using (project_id, block_number)
        where e.review_year = (select review_year from latest_review) and e.amount > 0 and r.is_direct
        group by e.project_id
    ) d
    inner join {{ ref('stg_rssystem_budgets') }} b using (project_id)
    where b.review_year = (select review_year from latest_review)
      and b.budget_year = b.review_year - 1
      and greatest(b.current_appropriation, b.execution_amount) > 0
      and d.direct_amount > 3 * greatest(b.current_appropriation, b.execution_amount)
),

government_payment as (
    select
        p.legal_entity_number,
        p.project_id,
        j.project_name,
        j.ministry,
        sum(p.amount)::bigint as amount,
        bool_or(p.is_direct) as is_direct,
        p.project_id in (select project_id from excluded_project) as is_excluded,
        j.source_url
    from payment p
    inner join {{ ref('stg_rssystem_projects') }} j
        on j.project_id = p.project_id and j.review_year = (select review_year from latest_review)
    group by all
),

government_payment_list as (
    select
        legal_entity_number,
        count(*) as government_payment_count,
        coalesce(sum(amount) filter (where not is_excluded), 0)::bigint as government_payment_total_amount,
        list({
            'project_id': project_id, 'project_name': project_name, 'ministry': ministry, 'amount': amount,
            'is_direct': is_direct, 'is_excluded': is_excluded, 'source_url': source_url
        } order by is_excluded, amount desc, project_id)[1:6] as government_payments
    from government_payment
    group by legal_entity_number
),

jp_financial_list as (
    select
        legal_entity_number,
        count(*) as financial_count,
        list({
            'period_end': period_end, 'is_consolidated': is_consolidated, 'form': null::varchar,
            'accounting_standard': accounting_standard, 'currency': 'JPY',
            'revenue': revenue::double, 'operating_income': operating_income::double,
            'net_income': net_income::double, 'total_assets': total_assets::double, 'source_url': source_url
        } order by period_end desc, is_consolidated desc)[1:5] as financials
    from {{ ref('stg_edinet_company_financials') }}
    where legal_entity_number is not null
    group by legal_entity_number
),

-- 決算期末の時点の投資指標。株価は、有報に書かれた PER か株主総利回りから EDINET のデータセットが求めた概算
jp_investment_metric_list as (
    select
        f.legal_entity_number,
        list({
            'period_end': f.period_end, 'is_consolidated': f.is_consolidated,
            'stock_price': m.stock_price::double, 'market_cap': m.market_cap::double,
            'per': m.per::double, 'pbr': m.pbr::double, 'roe': m.roe::double,
            'eps': f.basic_eps::double, 'bps': f.bps::double,
            'dividend_per_share': f.dividend_per_share::double, 'dividend_yield': m.dividend_yield::double,
            'source_url': f.source_url
        } order by f.period_end desc, f.is_consolidated desc)[1:5] as investment_metrics
    from {{ ref('stg_edinet_company_financials') }} f
    inner join {{ ref('stg_edinet_company_metrics') }} m using (edinet_code, period_end)
    where f.legal_entity_number is not null
      and f.securities_code is not null
      and coalesce(f.basic_eps, f.bps, m.per) is not null
    group by f.legal_entity_number
),

major_shareholder_list as (
    select
        legal_entity_number,
        list({
            'name': shareholder_name, 'shareholding_ratio': shareholding_ratio::double,
            'period_end': period_end, 'source_url': source_url
        } order by shareholding_ratio desc, shareholder_name)[1:10] as major_shareholders
    from (
        select *
        from {{ ref('stg_edinet_major_shareholders') }}
        where legal_entity_number is not null
        qualify dense_rank() over (partition by legal_entity_number order by period_end desc) = 1
    )
    group by legal_entity_number
),

public_fund_list as (
    select
        legal_entity_number,
        list({'title': title, 'issuer': issuer, 'event_date': event_date, 'amount': amount::bigint}
            order by amount desc nulls last, title, fund_id) filter (where fund_type = 'subsidy') as subsidies,
        list({'title': title, 'issuer': issuer, 'event_date': event_date, 'amount': amount::bigint}
            order by amount desc nulls last, title, fund_id) filter (where fund_type = 'procurement') as procurement_awards
    from {{ ref('profile_public_funds') }}
    group by legal_entity_number
),

edinet_name as (
    select legal_entity_number, any_value(filer_name_en order by edinet_code) as name_en
    from {{ ref('stg_edinet_companies') }}
    where legal_entity_number is not null and filer_name_en is not null
    group by legal_entity_number
),

-- 日本と米国の両方で開示している会社。Wikidata の 1 項目に法人番号 (P3225) と CIK (P5531) が 1 つずつ付いたもの
same_company as (
    select n.value as legal_entity_number, lpad(k.value, 10, '0') as cik
    from {{ ref('stg_wikidata_external_ids') }} n
    inner join {{ ref('stg_wikidata_external_ids') }} k using (id)
    where n.property = 'P3225' and k.property = 'P5531'
    qualify count(*) over (partition by n.value) = 1 and count(*) over (partition by k.value) = 1
),

us_company as (
    select * from {{ ref('stg_us_filings_companies') }} where len(tickers) > 0
),

jp as (
    select
        'JP-' || c.legal_entity_number as page_key,
        'JP' as country,
        c.legal_entity_number as company_id,
        c.name,
        coalesce(en.name_en, h.name_en) as name_en,
        c.company_kind,
        c.prefecture || c.city_and_county as location,
        c.industry,
        c.is_listed,
        c.securities_code as ticker,
        null::varchar as exchanges,
        if(u.cik is not null, [{'country': 'US', 'company_id': u.cik, 'name': u.name}], null) as same_as,
        coalesce(f.financial_count, 0) as financial_count,
        f.financials,
        i.investment_metrics,
        s.major_shareholders,
        c.subsidy_count,
        c.subsidy_total_amount,
        p.subsidies[1:6] as subsidies,
        c.procurement_count,
        c.procurement_total_amount::bigint as procurement_total_amount,
        p.procurement_awards[1:6] as procurement_awards,
        (select review_year - 1 from latest_review) as government_payment_fiscal_year,
        coalesce(g.government_payment_count, 0) as government_payment_count,
        coalesce(g.government_payment_total_amount, 0) as government_payment_total_amount,
        g.government_payments
    from {{ ref('profile_companies') }} c
    left join government_payment_list g using (legal_entity_number)
    left join jp_financial_list f using (legal_entity_number)
    left join jp_investment_metric_list i using (legal_entity_number)
    left join major_shareholder_list s using (legal_entity_number)
    left join public_fund_list p using (legal_entity_number)
    left join edinet_name en using (legal_entity_number)
    left join {{ ref('stg_houjin_bangou') }} h using (legal_entity_number)
    left join same_company sc using (legal_entity_number)
    left join us_company u on u.cik = sc.cik
    where c.is_listed or g.legal_entity_number is not null
),

us_financial_list as (
    select
        cik,
        count(*) as financial_count,
        list({
            'period_end': period_end, 'is_consolidated': null::boolean, 'form': form,
            'accounting_standard': case accounting_standard
                when 'us-gaap' then 'US GAAP' when 'ifrs-full' then 'IFRS' else accounting_standard end,
            'currency': currency,
            'revenue': revenue, 'operating_income': operating_income,
            'net_income': net_income, 'total_assets': total_assets, 'source_url': source_url
        } order by period_end desc, accession_number desc)[1:5] as financials
    from {{ ref('stg_us_filings_company_financials') }}
    group by cik
),

us_filing_list as (
    select
        cik,
        count(*) as filing_count,
        list({'form': form, 'filing_date': filing_date, 'document_url': document_url}
            order by filing_date desc, accession_number desc)[1:6] as filings
    from {{ ref('stg_us_filings_filings') }}
    where form in ('10-K', '10-Q', '8-K', '20-F', '40-F', '6-K')
      and cik in (select cik from us_company)
    group by cik
),

us as (
    select
        'US-' || u.cik as page_key,
        'US' as country,
        u.cik as company_id,
        u.name,
        u.name as name_en,
        u.sic_description as industry,
        u.state_of_incorporation_description as location,
        true as is_listed,
        u.tickers[1] as ticker,
        array_to_string(u.exchanges, ', ') as exchanges,
        if(c.company_id is not null, [{'country': 'JP', 'company_id': c.company_id, 'name': c.name}], null) as same_as,
        coalesce(f.financial_count, 0) as financial_count,
        f.financials,
        coalesce(d.filing_count, 0) as filing_count,
        d.filings
    from us_company u
    left join us_financial_list f using (cik)
    left join us_filing_list d using (cik)
    left join same_company sc using (cik)
    left join jp c on c.company_id = sc.legal_entity_number
)

select * from jp
union all by name
select * from us
order by page_key
