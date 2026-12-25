-- 法人番号が両方ある 2 社の組は、向きごとに 1 行。重なった行と、自分自身への行を返す
select holder_legal_entity_number, investee_legal_entity_number
from {{ ref('profile_company_relations') }}
where holder_legal_entity_number is not null and investee_legal_entity_number is not null
group by 1, 2
having count(*) > 1 or holder_legal_entity_number = investee_legal_entity_number
