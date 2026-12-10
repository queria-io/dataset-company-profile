with business_results as (
    select *
    from edinet.filings.business_results
    where legal_entity_number is not null and year_offset = 0
    qualify row_number() over (
        partition by legal_entity_number
        order by period_end desc nulls last, document_id desc
    ) = 1
)

select c.legal_entity_number
from {{ ref('profile_companies') }} c
left join business_results b on b.legal_entity_number = c.legal_entity_number
left join gbizinfo.corporate_activities.companies g on g.legal_entity_number = c.legal_entity_number
where (
        c.latest_net_sales_source = 'edinet.filings.business_results'
        and (
            c.latest_net_sales_period is distinct from cast(b.period_end as varchar)
            or c.latest_net_sales_source_id is distinct from b.document_id
            or c.latest_net_sales_source_url is distinct from
                'https://disclosure2.edinet-fsa.go.jp/WZEK0040.aspx?' || b.document_id
        )
    )
    or (
        c.latest_net_sales_source = 'gbizinfo.corporate_activities.companies'
        and (
            c.latest_net_sales_period is distinct from g.latest_fiscal_year
            or c.latest_net_sales_source_id is not null
            or c.latest_net_sales_source_url is not null
        )
    )
    or (
        c.latest_net_sales is null
        and (
            c.latest_net_sales_period is not null
            or c.latest_net_sales_source is not null
            or c.latest_net_sales_source_id is not null
            or c.latest_net_sales_source_url is not null
        )
    )
