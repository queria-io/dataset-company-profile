{{ config(severity='warn') }}
-- 業種があるのに共通の業種が付かない会社。元の分類に新しい業種が増えたら、対応表に足す
select page_key, industry
from {{ ref('profile_company_comparison') }}
where industry is not null and industry_group is null
