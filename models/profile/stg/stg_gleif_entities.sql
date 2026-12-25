{# gleif.legal_entities.entities を読む。Queria の公開データセットの表をこのデータセットの raw とみなす。ほかの LEI と重複した登録と、誤りで取り消された登録は使わない #}

select * from gleif.legal_entities.entities
where registration_status not in ('DUPLICATE', 'ANNULLED')
