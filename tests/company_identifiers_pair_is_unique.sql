-- 会社と ID の組は 1 行だけ。重複した組を返す
select country, company_id, id_type, id_value
from {{ ref('profile_company_identifiers') }}
group by country, company_id, id_type, id_value
having count(*) > 1
