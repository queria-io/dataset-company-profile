-- LEI は英数字 18 桁と検査用の数字 2 桁。形の違う値を返す
select country, company_id, id_value
from {{ ref('profile_company_identifiers') }}
where id_type = 'lei' and not regexp_full_match(id_value, '[A-Z0-9]{18}[0-9]{2}')
