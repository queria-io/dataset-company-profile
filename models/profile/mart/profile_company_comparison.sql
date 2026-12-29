-- 会社を国の区別なく比べるための表。1 社 1 行で、最新の決算期の値を報告の通貨・米ドル・円で持つ。
-- ほかの通貨は、米ドルの値に usd_<通貨>_average_rate か usd_<通貨>_closing_rate を掛けて出す。
-- 日本は EDINET に提出している上場企業、SEC に開示していてティッカーのある会社 (米国の外の会社を含む)、
-- 欧州で ESEF・UKSEF の年次報告書を出している会社。
-- 日本と米国の両方に開示している会社は EDINET の行だけを残し、SEC の側は same_as_page_key で指す。
-- 欧州と、日本か米国の両方に開示している会社は、欧州の行を残さない。
--
-- 時価総額・PER・PBR は決算期末の時点の概算。日本は有価証券報告書の PER か株主総利回りから、ほかは期末の終値と年次報告書の株数から計算したもの。
--
-- 換算は、期間の値 (売上高・利益) に期間の月平均レートの平均、期末の値 (資産・自己資本・時価総額) に期末の月の月末レートを使う。
-- 超インフレの通貨 (IAS 29) は、財務諸表が期末の貨幣価値で書かれるので、期間の値も月末レートで換算する (IAS 21 の 42 項)
{% set hyperinflationary = ['ARS', 'TRY', 'VES'] %}
{% set targets = ['jpy', 'eur', 'gbp', 'inr'] %}
{% set flows = ['revenue', 'operating_income', 'net_income', 'research_and_development_expenses'] %}
{% set stocks = ['total_assets', 'owners_equity', 'market_cap'] %}
{# 会社名の比較で、末尾から除く会社の形と「グループ」「ホールディングス」 #}
{% set legal_forms = [
    'plc', 'p l c', 'public limited company', 'public ltd co', 'ltd', 'limited', 'inc', 'incorporated', 'corp',
    'corporation', 'co', 'company', 'sa', 's a', 'nv', 'n v', 'ab', 'asa', 'a s', 'as', 'se', 's e', 'spa', 's p a',
    'oyj', 'ag', 'sca', 's c a', 'aktiebolag', 'aktieselskab', 'societe anonyme', 'group', 'holding', 'holdings',
] %}

with jp_company as (
    select
        'JP-' || legal_entity_number as page_key,
        'JP' as country,
        legal_entity_number as company_id,
        edinet_code,
        filer_name as name,
        filer_name_en as name_en,
        securities_code as ticker,
        listing_status = '上場' as is_listed,
        industry
    from {{ ref('stg_edinet_companies') }}
    where legal_entity_number is not null and securities_code is not null
),

us_company as (
    select
        'US-' || cik as page_key,
        'US' as country,
        cik as company_id,
        business_address_country_code as headquarters_country_code,
        name,
        tickers[1] as ticker,
        -- 店頭 (OTC) だけの会社と、取引所の記載が無い会社は上場としない
        len(list_filter(exchanges, lambda e: e not in ('', 'OTC'))) > 0 as is_listed,
        sic,
        sic_description as industry
    from {{ ref('stg_us_filings_companies') }}
    where len(tickers) > 0
),

-- 日本と米国の両方に開示している会社。Wikidata で決まる組と、本社が日本で英語の社名が一致する組
-- (Co.／Company、Ltd.／Limited などの書き方の違いだけを除いて比べる)
english_name as (
    select
        page_key,
        country,
        list_transform(
            string_split_regex(lower(name), '[^a-z0-9]+'),
            lambda w: case w when 'company' then 'co' when 'limited' then 'ltd' when 'corporation' then 'corp' else w end
        ).array_to_string('') as name_key
    from (
        select page_key, country, name_en as name from jp_company
        union all
        select page_key, country, name from us_company where headquarters_country_code = 'JP'
    )
),

same_company as (
    select p.page_key as jp_page_key, 'US-' || s.company_id as us_page_key
    from {{ ref('profile_company_pages') }} as p, unnest(p.same_as) as t(s)
    where p.country = 'JP' and s.country = 'US'
    union
    select j.page_key, u.page_key
    from english_name as j
    inner join english_name as u using (name_key)
    where j.country = 'JP' and u.country = 'US' and name_key <> ''
),

-- 欧州の会社。英語の名前は、名前がラテン文字でないとき (ギリシャ語や韓国語など) に LEI の登録の英語名かローマ字の名前を使う
eu_company as (
    select
        f.country_code || '-' || f.lei as page_key,
        f.country_code as country,
        f.lei as company_id,
        coalesce(g.headquarters_address_country_code, f.country_code) as headquarters_country_code,
        [f.country_code, g.headquarters_address_country_code, g.legal_address_country_code] as country_codes,
        f.name,
        if(regexp_matches(f.name, '[\x{0370}-\x{1FFF}\x{3000}-\x{FFEF}]'), o.name, f.name) as name_en,
        g.name as registered_name,
        g.legal_entity_number
    from (select distinct lei, name, country_code from {{ ref('stg_european_filings_company_financials') }}) as f
    left join {{ ref('stg_gleif_entities') }} as g using (lei)
    left join (
        select
            lei,
            arg_min(name, (case name_type
                when 'ALTERNATIVE_LANGUAGE_LEGAL_NAME' then 1
                when 'PREFERRED_ASCII_TRANSLITERATED_LEGAL_NAME' then 2
                else 3 end, name)) as name
        from {{ ref('stg_gleif_other_names') }}
        where name_type in ('PREFERRED_ASCII_TRANSLITERATED_LEGAL_NAME', 'AUTO_ASCII_TRANSLITERATED_LEGAL_NAME')
           or (name_type = 'ALTERNATIVE_LANGUAGE_LEGAL_NAME' and name_language_code = 'en')
        group by lei
    ) as o using (lei)
),

jp_financial as (
    select
        f.edinet_code as source_id,
        f.period_start, f.period_end,
        f.accounting_standard,
        f.is_consolidated,
        'JPY' as currency,
        {% for c in flows + ['total_assets', 'owners_equity'] %}
        f.{{ c }}::double as {{ c }},
        {% endfor %}
        f.roe, f.revenue_growth,
        f.number_of_employees,
        m.market_cap::double as market_cap, m.per::double as per, m.pbr::double as pbr,
        m.dividend_yield::double as dividend_yield,
        f.source_url
    from {{ ref('stg_edinet_company_financials') }} as f
    left join {{ ref('stg_edinet_company_metrics') }} as m using (edinet_code, period_end)
),

us_financial as (
    select
        f.cik as source_id,
        -- 期間の値を 1 つも書いていない書類は開始日が無いので、換算のために 1 年とみなす
        coalesce(period_start, (f.period_end - interval 1 year + interval 1 day)::date) as period_start,
        f.period_end,
        case accounting_standard when 'us-gaap' then 'US GAAP' when 'ifrs-full' then 'IFRS' end as accounting_standard,
        null::boolean as is_consolidated,
        currency,
        {% for c in flows + ['total_assets', 'owners_equity'] %}
        {{ c }},
        {% endfor %}
        roe, revenue_growth,
        m.market_cap_usd,
        f.source_url
    from {{ ref('stg_us_filings_company_financials') }} as f
    left join {{ ref('stg_us_filings_company_market_caps') }} as m using (cik, period_end)
),

eu_financial as (
    select
        lei as source_id,
        period_start, period_end,
        'IFRS' as accounting_standard,
        is_consolidated,
        currency,
        {% for c in flows + ['total_assets', 'owners_equity'] %}
        {{ c }},
        {% endfor %}
        roe, revenue_growth,
        source_url
    from {{ ref('stg_european_filings_company_financials') }}
),

financial as (
    select
        *,
        -- 伸びは、期間が 1 年の決算どうしで、会計基準と通貨が替わっていないときだけ計算する
        date_diff('day', period_start, period_end) between 350 and 380 as is_full_year
    from (
        select * from jp_financial
        union all by name select * from us_financial
        union all by name select * from eu_financial
    )
),

latest as (
    select *
    from financial
    qualify row_number() over (partition by source_id order by period_end desc) = 1
        and period_end > max(period_end) over () - interval 2 year
),

with_growth as (
    select
        l.*,
        l.revenue / p.revenue as revenue_ratio_3y
    from latest as l
    left join financial as p
        on p.source_id = l.source_id
        and p.period_end between l.period_end - interval 1110 day and l.period_end - interval 1080 day
        and p.accounting_standard = l.accounting_standard
        and p.currency = l.currency
        and p.is_consolidated is not distinct from l.is_consolidated
        and p.is_full_year and l.is_full_year
        and p.revenue > 0 and l.revenue >= 0
    qualify row_number() over (partition by l.source_id order by p.period_end desc) = 1
),

rate as (
    select currency_code, month, average_rate, closing_rate from {{ ref('stg_bis_us_dollar_exchange_rates') }}
),

-- 決算期と通貨の組ごとの、1 米ドルに当たる額。52〜53 週の決算期は、月の半分より多く入る月を期間に数える
period_rate as (
    select
        t.currency, t.period_start, t.period_end,
        avg(r.average_rate) as average_rate,
        max(r.closing_rate) filter (where r.month = date_trunc('month', t.period_end - interval 7 day)) as closing_rate
    from (
        select distinct c.currency, period_start, period_end
        from latest, unnest([currency, '{{ targets | join("', '") | upper }}']) as c(currency)
        where c.currency <> 'USD'
    ) as t
    inner join rate as r
        on r.currency_code = t.currency
        and r.month between date_trunc('month', t.period_start + interval 15 day)
            and date_trunc('month', t.period_end - interval 7 day)
    group by all
    union all
    select distinct 'USD', period_start, period_end, 1.0, 1.0 from latest
),

-- SEC に開示している会社の株価は米ドルなので、時価総額を期末のレートで報告の通貨にしてから、PER と PBR を計算する。
-- 赤字と、期間が 1 年でない決算期の PER、自己資本が 0 以下の PBR は意味を持たないので空にする
valued as (
    select
        f.* replace (
            coalesce(f.market_cap, f.market_cap_usd * r.closing_rate) as market_cap,
            coalesce(
                f.per,
                if(f.net_income > 0 and f.is_full_year, round(f.market_cap_usd * r.closing_rate / f.net_income, 2), null)
            ) as per,
            coalesce(
                f.pbr,
                if(f.owners_equity > 0, round(f.market_cap_usd * r.closing_rate / f.owners_equity, 2), null)
            ) as pbr
        ),
        r.average_rate,
        r.closing_rate,
        if(f.currency in ('{{ hyperinflationary | join("', '") }}'), r.closing_rate, r.average_rate) as flow_rate
    from with_growth as f
    left join period_rate as r
        on r.currency = f.currency and r.period_start = f.period_start and r.period_end = f.period_end
),

-- 米国と欧州の両方に開示している会社。本社か届け出の国が同じで名前が一致する組と、
-- 同じ期末・同じ通貨の総資産と純利益がどちらも一致する組
name_key as (
    select
        lei, cik, country_codes,
        replace(regexp_replace(
            trim(regexp_replace(lower(strip_accents(regexp_replace(name, '/[A-Z]+/?$', ''))), '[^a-z0-9]+', ' ', 'g')),
            '( ({{ legal_forms | join('|') }}))+$', ''
        ), ' ', '') as name_key
    from (
        select company_id as lei, null as cik, country_codes, unnest([name, registered_name]) as name from eu_company
        union all
        select null, company_id, [headquarters_country_code], name from us_company
    )
),

eu_us_company as (
    select e.lei, u.cik
    from name_key as e
    inner join name_key as u using (name_key)
    where e.lei is not null and u.cik is not null and name_key <> ''
        and list_contains(e.country_codes, u.country_codes[1])
    union
    select e.source_id, u.source_id
    from eu_financial as e
    inner join us_financial as u using (period_end, currency, total_assets, net_income)
    where net_income <> 0
),

company as (
    select
        j.edinet_code as source_id, j.page_key, j.country, j.company_id,
        'JP' as headquarters_country_code,
        s.us_page_key as same_as_page_key,
        j.name, j.name_en, j.ticker, j.is_listed, j.industry,
        i.industry_group, i.industry_group_name, i.industry_group_name_en
    from jp_company as j
    left join (select jp_page_key, min(us_page_key) as us_page_key from same_company group by 1) as s
        on s.jp_page_key = j.page_key
    left join {{ ref('industry_correspondences') }} as i on i.classification = 'edinet' and i.code_from = j.industry
    union all by name
    select
        u.company_id as source_id, u.page_key, u.country, u.company_id, u.headquarters_country_code,
        u.name, u.name as name_en, u.ticker, u.is_listed, u.industry,
        i.industry_group, i.industry_group_name, i.industry_group_name_en
    from us_company as u
    left join {{ ref('industry_correspondences') }} as i
        on i.classification = 'sic' and u.sic between i.code_from and i.code_to
    where u.page_key not in (select us_page_key from same_company)
    union all by name
    select company_id as source_id, page_key, country, company_id, headquarters_country_code, name, name_en
    from eu_company
    where company_id not in (
            select lei from eu_us_company
            where cik in (select company_id from us_company) and cik in (select source_id from latest)
        )
        and coalesce(legal_entity_number, '') not in (select company_id from jp_company)
)

select
    c.* exclude (source_id),
    f.period_start,
    f.period_end,
    f.accounting_standard,
    f.is_consolidated,
    f.currency,
    f.average_rate as usd_average_rate,
    f.closing_rate as usd_closing_rate,
    {% for t in targets %}
    {{ t }}.average_rate as usd_{{ t }}_average_rate,
    {{ t }}.closing_rate as usd_{{ t }}_closing_rate,
    {% endfor %}
    {% for c in flows %}
    f.{{ c }},
    round(f.{{ c }} / f.flow_rate) as {{ c }}_usd,
    round(f.{{ c }} / f.flow_rate * jpy.average_rate) as {{ c }}_jpy,
    {% endfor %}
    {% for c in stocks %}
    f.{{ c }},
    round(f.{{ c }} / f.closing_rate) as {{ c }}_usd,
    round(f.{{ c }} / f.closing_rate * jpy.closing_rate) as {{ c }}_jpy,
    {% endfor %}
    round(f.operating_income / nullif(f.revenue, 0), 4) as operating_margin,
    round(f.net_income / nullif(f.revenue, 0), 4) as net_margin,
    -- 自己資本が 0 以下だと、赤字の会社の ROE がプラスになる。純利益と符号が違う ROE は、期首と期末の平均が 0 以下
    if(f.owners_equity <= 0 or f.roe * f.net_income < 0, null, f.roe) as roe,
    round(f.owners_equity / nullif(f.total_assets, 0), 4) as equity_ratio,
    if(f.is_full_year, f.revenue_growth, null) as revenue_growth,
    round(power(f.revenue_ratio_3y, 1 / 3.0) - 1, 4) as revenue_growth_3y,
    f.per,
    f.pbr,
    f.dividend_yield,
    f.number_of_employees,
    f.source_url
from company as c
inner join valued as f using (source_id)
{% for t in targets %}
left join period_rate as {{ t }}
    on {{ t }}.currency = '{{ t | upper }}' and {{ t }}.period_start = f.period_start and {{ t }}.period_end = f.period_end
{% endfor %}
-- 金・原油・暗号資産などを持つだけの上場投資信託は会社ではない。業種が商品先物の仲介 (SIC 6221) で、売上高が無い
where not (c.country = 'US' and coalesce(c.industry, '') = 'Commodity Contracts Brokers & Dealers' and f.revenue is null)
    -- 欧州の会社で、BIS に為替レートの無い通貨 (ザンビアの旧通貨など) を使うものは比べられない
    and (c.country in ('JP', 'US') or f.closing_rate is not null)
order by revenue_usd desc nulls last, page_key
