{# edinet.main.mart_human_capital を読む。Queria の公開データセットの表をこのデータセットの raw とみなす #}

select * rename (corporate_number as legal_entity_number, sec_code as securities_code, doc_id as document_id) from edinet.main.mart_human_capital
