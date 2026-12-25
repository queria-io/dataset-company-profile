-- 会社のページを名前・英語名・証券コードから探すための一覧。1 行が profile_company_pages の 1 社
select
    page_key,
    country,
    company_id,
    name,
    name_en,
    ticker,
    location,
    industry,
    is_listed,
    financials[1].revenue as latest_revenue,
    financials[1].currency as latest_revenue_currency
from {{ ref('profile_company_pages') }}
order by page_key
