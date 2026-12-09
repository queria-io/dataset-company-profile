{# houjin_bangou.main.mart_houjin_bangou を読む。Queria の公開データセットの表をこのデータセットの raw とみなす #}

select * rename (
    corporate_number as legal_entity_number,
    prefecture_name as prefecture,
    lg_code as local_government_code,
    city_name as city_and_county
) from houjin_bangou.main.mart_houjin_bangou
