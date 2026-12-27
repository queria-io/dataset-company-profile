{# us_filings.filings.company_market_caps を読む。Queria の公開データセットの表をこのデータセットの raw とみなす。
   持株会社への移行などで CIK が変わり、自分の年次報告書がまだ無い会社は、前の CIK の行を今の CIK の行として読む #}

select t.* replace (coalesce(c.cik, t.cik) as cik)
from us_filings.filings.company_market_caps as t
left join {{ ref('stg_us_filings_companies') }} as c on c.predecessor_cik = t.cik
