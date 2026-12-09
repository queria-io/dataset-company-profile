with subsidy as (
    select
        legal_entity_number,
        count(*) as subsidy_count,
        count(*) filter (where amount is null) as null_amount_count,
        sum(amount) as known_total_amount
    from gbizinfo.corporate_activities.subsidies
    where legal_entity_number is not null
    group by legal_entity_number
)

select c.legal_entity_number
from {{ ref('profile_companies') }} c
left join subsidy s on s.legal_entity_number = c.legal_entity_number
where c.subsidy_count is distinct from coalesce(s.subsidy_count, 0)
   or c.subsidy_total_amount is distinct from case
       when s.subsidy_count is null then 0
       when s.null_amount_count = 0 then s.known_total_amount
   end
