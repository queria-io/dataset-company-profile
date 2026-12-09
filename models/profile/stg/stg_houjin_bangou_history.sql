{# houjin_bangou.main.mart_houjin_bangou_history を読む。Queria の公開データセットの表をこのデータセットの raw とみなす #}

select * rename (corporate_number as legal_entity_number) from houjin_bangou.main.mart_houjin_bangou_history
