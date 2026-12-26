-- 報告の通貨の値がある会社は、米ドルと円の値もある (為替レートの無い通貨が混ざったら気づく)
select page_key, currency, period_end
from {{ ref('profile_company_comparison') }}
where (total_assets is not null and (total_assets_usd is null or total_assets_jpy is null))
   or (revenue is not null and (revenue_usd is null or revenue_jpy is null))
