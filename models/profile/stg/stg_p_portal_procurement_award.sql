{# p_portal.main.procurement_award を読む。Queria の公開データセットの表をこのデータセットの raw とみなす。
   列は配布元の語彙の名前 (legal_entity_number など) なので、このデータセットの名前にそろえる #}

select
    legal_entity_number as corporate_number,
    award_party as trade_name,
    project_name as procurement_item_name,
    award_price,
    award_date,
    organization_name as ministry_name,
    cft_id as procurement_item_no
from p_portal.main.procurement_award
