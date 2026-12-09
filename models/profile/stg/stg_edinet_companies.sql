{# edinet.main.mart_companies を読む。Queria の公開データセットの表をこのデータセットの raw とみなす #}

select * rename (corporate_number as legal_entity_number, sec_code as securities_code) from edinet.main.mart_companies
