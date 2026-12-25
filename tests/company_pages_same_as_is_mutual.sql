-- 日本と米国の対応は両方のページに付く。片方だけに付いた行を返す
with link as (
    select page_key, s.country || '-' || s.company_id as other_key
    from {{ ref('profile_company_pages') }}, unnest(same_as) as t(s)
)

select a.page_key, a.other_key
from link a
left join link b on b.page_key = a.other_key and b.other_key = a.page_key
where b.page_key is null
