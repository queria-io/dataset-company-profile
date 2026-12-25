-- ROR の ID は 0 で始まる 9 文字で、末尾の 2 文字は検査用の数字。形の違う値を返す
select country, company_id, id_value
from {{ ref('profile_company_identifiers') }}
where id_type = 'ror' and not regexp_full_match(id_value, '0[0-9a-z]{6}[0-9]{2}')
