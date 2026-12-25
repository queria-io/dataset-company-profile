-- 繰り返しの項目は決めた件数まで。超えた行と、件数の列より長い行を返す
select page_key
from {{ ref('profile_company_pages') }}
where len(financials) > 5 or len(financials) > financial_count
   or len(investment_metrics) > 5
   or len(major_shareholders) > 10
   or len(subsidies) > 6 or len(subsidies) > subsidy_count
   or len(procurement_awards) > 6 or len(procurement_awards) > procurement_count
   or len(government_payments) > 6 or len(government_payments) > government_payment_count
   or len(filings) > 6 or len(filings) > filing_count
