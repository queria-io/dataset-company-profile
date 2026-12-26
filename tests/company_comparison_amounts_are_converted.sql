-- 報告の通貨の値がある会社は米ドルと円の値もあり、換算のレートはすべての行にある (為替レートの無い通貨が混ざったら気づく)
select page_key, currency, period_end
from {{ ref('profile_company_comparison') }}
where (total_assets is not null and (total_assets_usd is null or total_assets_jpy is null))
   or (revenue is not null and (revenue_usd is null or revenue_jpy is null))
   or (usd_jpy_average_rate + usd_jpy_closing_rate + usd_eur_average_rate + usd_eur_closing_rate + usd_gbp_average_rate + usd_gbp_closing_rate + usd_inr_average_rate + usd_inr_closing_rate) is null
