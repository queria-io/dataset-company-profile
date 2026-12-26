-- 会社どうしの出資の関係。1 行が出資する側 (holder) と出資される側 (investee) の 1 組。
-- 有価証券報告書の「大株主の状況」と「関係会社の状況」を、提出者ごとに最新の年度だけ読む。
-- 相手の会社は名前しか書かれていないので、現存する法人の商号と照合して法人番号を付ける

{# 全角の英数字と記号を半角にする。halfwidth_open ~ 式 ~ halfwidth_close で使う #}
{% set halfwidth_open = "translate(" %}
{% set halfwidth_close %}, '！＂＃＄％＆＇（）＊＋，－．／０１２３４５６７８９：；＜＝＞？＠ＡＢＣＤＥＦＧＨＩＪＫＬＭＮＯＰＱＲＳＴＵＶＷＸＹＺ［＼］＾＿｀ａｂｃｄｅｆｇｈｉｊｋｌｍｎｏｐｑｒｓｔｕｖｗｘｙｚ｛｜｝～　', '!"#$%&''()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\]^_`abcdefghijklmnopqrstuvwxyz{|}~ '){% endset %}

{# 商号の比較に使う文字列: 法人格の略記を戻し、かっこ書き (信託口・常任代理人など) と空白を除く #}
{% set name_key_open = "regexp_replace(regexp_replace(replace(replace(replace(replace(replace(replace(replace(" ~ halfwidth_open %}
{% set name_key_close = halfwidth_close ~ ", '㈱', '株式会社'), '㈲', '有限会社'), '(株)', '株式会社'), '(有)', '有限会社'), '(同)', '合同会社'), '(資)', '合資会社'), '(名)', '合名会社'), '\\([^)]*\\)?', '', 'g'), '\\s', '', 'g')" %}

{# name_key から法人格を取り出す。無ければ空文字 #}
{% set legal_form_open = "coalesce(regexp_extract(" %}
{% set legal_form_close = ", '株式会社|有限会社|合同会社|合資会社|合名会社'), '')" %}

{# name_key から法人格と区切りの記号を除き、英字を大文字に、小書きの仮名を大きい仮名にする (法人名寄せ API と同じ規則) #}
{% set core_name_open = "translate(upper(regexp_replace(regexp_replace(" %}
{% set core_name_close = ", '株式会社|有限会社|合同会社|合資会社|合名会社', '', 'g'), '[・‐―−–—-]', '', 'g')), 'ァィゥェォッャュョヮヵヶぁぃぅぇぉっゃゅょゎ', 'アイウエオツヤユヨワカケあいうえおつやゆよわ')" %}

with corporations as (
    select
        legal_entity_number,
        name,
        {{ name_key_open }}name{{ name_key_close }} as name_key,
        regexp_replace(coalesce(city_and_county, ''), '\s', '', 'g') as city
    from {{ ref('stg_houjin_bangou') }}
),

-- 同じ商号の法人が 1 つだけの商号
unique_names as (
    select name_key, any_value(legal_entity_number) as legal_entity_number
    from corporations
    group by name_key
    having count(*) = 1
),

shareholders as (
    select
        legal_entity_number as filer_number,
        filer_name,
        document_id,
        period_end,
        'shareholder' as relation,
        cast(null as varchar) as category,
        true as counterpart_holds,
        shareholder_name as counterpart_name,
        shareholder_address as counterpart_address,
        cast(null as double) as voting_rights_ratio,
        cast(shareholding_ratio as double) as shareholding_ratio,
        -- 信託口などの口座の名義。かっこの後ろに注記の番号が付く書き方 (「(信託口)(注)1」) と、
        -- かっこの無い書き方 (「信託口」「退職給付信託 Ａ口 再信託受託者 Ｂ銀行」) も拾う。
        -- 常任代理人が信託銀行なだけの行 (「Ａ生命 (常任代理人 Ｂ信託銀行)」) は拾わない
        regexp_matches(
            {{ halfwidth_open }}shareholder_name{{ halfwidth_close }},
            '信託[^()]*口|年金口|特金口|投信口|退給口|再信託受託者'
        ) as is_trust_account
    from {{ ref('stg_edinet_major_shareholders') }}
    where legal_entity_number is not null
    qualify fiscal_year = max(fiscal_year) over (partition by edinet_code)
),

-- 区分の読めなかった行と、「その他の関係会社の子会社」のように出資の向きが決まらない行は使わない
affiliates as (
    select
        legal_entity_number as filer_number,
        filer_name,
        document_id,
        period_end,
        case
            when category_group in ('親会社', '連結子会社', '非連結子会社') then 'subsidiary'
            when category_group = '持分法適用会社・関連会社'
                and category like '%子会社%' and category not like '%関連会社%' then 'subsidiary'
            else 'affiliate'
        end as relation,
        category,
        category_group in ('親会社', 'その他の関係会社') as counterpart_holds,
        name as counterpart_name,
        address as counterpart_address,
        -- 議決権の向き (所有・被所有) が区分と合い、0 から 1 に収まる行だけ、割合を使う
        case
            when voting_rights_held_by_affiliate = (category_group in ('親会社', 'その他の関係会社'))
                and voting_rights_ratio between 0 and 1
                then cast(voting_rights_ratio as double)
        end as voting_rights_ratio,
        cast(null as double) as shareholding_ratio,
        false as is_trust_account
    from {{ ref('stg_edinet_affiliated_entities') }}
    where legal_entity_number is not null
      and name is not null
      and category_group is not null
      and (category_group <> 'その他の関係会社' or category = 'その他の関係会社')
    qualify fiscal_year = max(fiscal_year) over (partition by edinet_code)
),

reported as (
    select
        *,
        row_number() over () as reported_id,
        {{ name_key_open }}counterpart_name{{ name_key_close }} as name_key,
        -- 法人番号の付かない相手を見分ける文字列。かっこ書きを残す (「Ａ (Taiwan) Ltd.」と「Ａ (Korea) Ltd.」は別の会社)
        regexp_replace({{ halfwidth_open }}counterpart_name{{ halfwidth_close }}, '\s', '', 'g') as written_key,
        regexp_replace({{ halfwidth_open }}coalesce(counterpart_address, ''){{ halfwidth_close }}, '\s', '', 'g') as address_key
    from (select * from shareholders union all select * from affiliates)
),

-- 同じ商号の法人が複数あるとき、書類に書かれた住所の市区町村に本店のある法人が 1 つだけならそれにする
by_city as (
    select r.reported_id, any_value(c.legal_entity_number) as legal_entity_number
    from reported r
    join corporations c
        on {{ core_name_open }}c.name_key{{ core_name_close }} = {{ core_name_open }}r.name_key{{ core_name_close }}
        and {{ legal_form_open }}c.name_key{{ legal_form_close }} = {{ legal_form_open }}r.name_key{{ legal_form_close }}
    where c.city <> '' and contains(r.address_key, c.city)
    group by r.reported_id
    having count(*) = 1
),

matched as (
    select
        r.*,
        coalesce(u.legal_entity_number, b.legal_entity_number) as counterpart_number,
        case
            when u.legal_entity_number is not null then 'name'
            when b.legal_entity_number is not null then 'name_and_city'
        end as match_method
    from reported r
    left join unique_names u using (name_key)
    left join by_city b using (reported_id)
),

-- 出資する側とされる側に並べ直す。法人番号の付かない大株主 (個人・外国の機関など) と、提出者自身 (自己株式) は載せない
directed as (
    select
        case when counterpart_holds then counterpart_number else filer_number end as holder_legal_entity_number,
        case when counterpart_holds then filer_number else counterpart_number end as investee_legal_entity_number,
        case when counterpart_holds then counterpart_name else filer_name end as holder_reported_name,
        case when counterpart_holds then filer_name else counterpart_name end as investee_reported_name,
        case when counterpart_holds then 'investee' else 'holder' end as reported_by,
        written_key as counterpart_key,
        relation,
        category,
        voting_rights_ratio,
        shareholding_ratio,
        is_trust_account,
        match_method,
        period_end,
        document_id
    from matched
    where (relation <> 'shareholder' or counterpart_number is not null)
      and counterpart_number is distinct from filer_number
),

-- 同じ 2 社の関係は 1 行にまとめる (大株主と「その他の関係会社」、親会社の書類と子会社の書類など)。
-- 相手に法人番号が付かない行は、提出者と相手の名前ごとに 1 行にする
grouped as (
    select
        holder_legal_entity_number,
        investee_legal_entity_number,
        any_value(holder_reported_name order by reported_by, period_end desc, holder_reported_name) as holder_reported_name,
        any_value(investee_reported_name order by reported_by desc, period_end desc, investee_reported_name) as investee_reported_name,
        case min(case relation when 'subsidiary' then 1 when 'affiliate' then 2 else 3 end)
            when 1 then 'subsidiary' when 2 then 'affiliate' else 'shareholder'
        end as relation,
        -- 残した関係を書いた行の区分。出資する側の書類、新しい書類の順に選ぶ
        any_value(category order by
            case relation when 'subsidiary' then 1 when 'affiliate' then 2 else 3 end,
            reported_by, period_end desc, category
        ) filter (where category is not null) as category,
        coalesce(
            max(voting_rights_ratio) filter (where reported_by = 'holder'),
            max(voting_rights_ratio)
        ) as voting_rights_ratio,
        sum(shareholding_ratio) as shareholding_ratio,
        coalesce(bool_and(is_trust_account) filter (where relation = 'shareholder'), false) as is_trust_account,
        bool_or(reported_by = 'holder') as is_reported_by_holder,
        bool_or(reported_by = 'investee') as is_reported_by_investee,
        max_by(document_id, {'period_end': period_end, 'document_id': document_id}) filter (where reported_by = 'holder') as holder_document_id,
        max_by(document_id, {'period_end': period_end, 'document_id': document_id}) filter (where reported_by = 'investee') as investee_document_id,
        min(match_method) as match_method,
        max(period_end) as period_end,
        any_value(counterpart_key) as counterpart_key
    from directed
    group by
        holder_legal_entity_number,
        investee_legal_entity_number,
        case when holder_legal_entity_number is null or investee_legal_entity_number is null then counterpart_key end
)

select
    md5(concat_ws(
        '|',
        coalesce(g.holder_legal_entity_number, g.counterpart_key),
        coalesce(g.investee_legal_entity_number, g.counterpart_key)
    )) as relation_id,
    g.holder_legal_entity_number,
    coalesce(h.name, g.holder_reported_name) as holder_name,
    g.investee_legal_entity_number,
    coalesce(i.name, g.investee_reported_name) as investee_name,
    g.relation,
    g.category,
    g.voting_rights_ratio,
    g.shareholding_ratio,
    greatest(g.voting_rights_ratio, g.shareholding_ratio) as ratio,
    g.is_trust_account,
    g.is_reported_by_holder,
    g.is_reported_by_investee,
    g.match_method,
    g.period_end,
    g.holder_document_id,
    g.investee_document_id
from grouped g
left join corporations h on h.legal_entity_number = g.holder_legal_entity_number
left join corporations i on i.legal_entity_number = g.investee_legal_entity_number
order by g.holder_legal_entity_number, g.investee_legal_entity_number, relation_id
