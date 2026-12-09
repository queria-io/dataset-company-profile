-- 有報と訂正有報の財務の値を、1 書類 1 行で、EDINET で公表された日時とともに法人番号から引けるように並べる。
-- 値は edinet.main.mart_company_financial_history のまま。法人番号の無い提出者 (外国会社など) は含めない
select
    -- 法人番号から引くときに読むファイル (法人番号の下 3 桁ごとに分けて書く。dbt_project.yml)
    right(legal_entity_number, 3) as shard,
    legal_entity_number,
    * exclude (legal_entity_number)
from {{ ref('stg_edinet_financial_history') }}
where legal_entity_number is not null
order by legal_entity_number, period_end, disclosed_at, document_id
