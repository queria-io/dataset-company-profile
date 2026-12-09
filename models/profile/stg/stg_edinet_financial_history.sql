{# edinet.main.mart_company_financial_history を読む。Queria の公開データセットの表をこのデータセットの raw とみなす #}

select * rename (
    corporate_number as legal_entity_number,
    sec_code as securities_code,
    doc_id as document_id,
    original_doc_id as original_document_id
) from edinet.main.mart_company_financial_history
