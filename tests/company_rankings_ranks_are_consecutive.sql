-- 順位は 1 から続き、上位 100 社まで。値は大きい順。外れた順位表を返す
select ranking_key
from {{ ref('profile_company_rankings') }}
where len(companies) > 100
   or len(companies) <> least(company_count, 100)
   or list_transform(companies, x -> x.rank) <> range(1, len(companies) + 1)
   or list_transform(companies, x -> x.value) <> list_reverse_sort(list_transform(companies, x -> x.value))
