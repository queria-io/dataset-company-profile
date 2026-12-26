-- 報告の通貨の値がある会社は、選べる通貨の値もすべてある (為替レートの無い通貨が混ざったら気づく)
select page_key, currency, period_end
from {{ ref('profile_company_comparison') }}
where (total_assets is not null and (total_assets_usd + total_assets_jpy + total_assets_eur + total_assets_gbp + total_assets_inr) is null)
   or (revenue is not null and (revenue_usd + revenue_jpy + revenue_eur + revenue_gbp + revenue_inr) is null)
