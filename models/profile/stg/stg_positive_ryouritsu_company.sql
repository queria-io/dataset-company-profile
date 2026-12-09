{# positive_ryouritsu.josei_katsuyaku.company を読む。Queria の公開データセットの表をこのデータセットの raw とみなす #}

select * rename (corporate_number as legal_entity_number) from positive_ryouritsu.josei_katsuyaku.company
