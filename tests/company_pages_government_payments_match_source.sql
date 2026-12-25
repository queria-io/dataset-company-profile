-- 国の事業からの受取の件数は、最新のレビュー年度の支出先の事業の数と一致する。合わない法人を返す
with latest as (
    select max(review_year) as review_year from rssystem.review.block_flows
),

source as (
    select e.legal_entity_number, count(distinct e.project_id) as project_count
    from rssystem.review.expenditures e
    where e.review_year = (select review_year from latest)
      and e.amount > 0
      and exists (
          select 1 from rssystem.review.block_flows f
          where f.review_year = e.review_year and f.project_id = e.project_id and f.payee_block_number = e.block_number
      )
      and exists (
          select 1 from rssystem.review.projects j
          where j.review_year = e.review_year and j.project_id = e.project_id
      )
    group by e.legal_entity_number
)

select p.company_id
from {{ ref('profile_company_pages') }} p
left join source s on s.legal_entity_number = p.company_id
where p.country = 'JP'
  and p.government_payment_count is distinct from coalesce(s.project_count, 0)
