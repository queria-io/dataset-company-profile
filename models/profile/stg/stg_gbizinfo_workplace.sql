{# gbizinfo.main.mart_gbizinfo_workplace を読む。Queria の公開データセットの表をこのデータセットの raw とみなす #}

select * rename (corporate_number as legal_entity_number) from gbizinfo.main.mart_gbizinfo_workplace
