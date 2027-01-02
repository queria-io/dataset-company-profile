# 企業カルテ

法人番号を軸に、法人の基本情報・企業属性・上場情報・最新の売上高・人的資本の指標をまとめたデータセットです。補助金と国の落札は 1 件 1 行で、有価証券報告書の財務の値は訂正を含めて 1 書類 1 行で引けます。

## 出典と利用条件

Queria の公開データセットを読んで作ります。

| 原典 | 使うテーブル |
| --- | --- |
| 国税庁法人番号公表サイト | `houjin_bangou.legal_entities.legal_entity_numbers`、`houjin_bangou.legal_entities.legal_entity_number_changes` |
| gBizINFO | `gbizinfo.corporate_activities.companies`、`gbizinfo.corporate_activities.workplaces`、`gbizinfo.corporate_activities.subsidies` |
| EDINET | `edinet.filings.companies`、`edinet.filings.human_capital`、`edinet.filings.company_financial_history` |
| 調達ポータル | `p_portal.main.procurement_award` |
| 女性の活躍推進企業データベース | `positive_ryouritsu.josei_katsuyaku.company` |
| 行政事業レビュー見える化サイト | `rssystem.review.projects`、`rssystem.review.expenditures`、`rssystem.review.block_flows`、`rssystem.review.budgets` |
| EDINET（決算・大株主・関係会社） | `edinet.filings.company_financials`、`edinet.filings.company_major_shareholders`、`edinet.filings.affiliated_entities` |
| SEC EDGAR | `us_filings.filings.companies`、`us_filings.filings.company_financials`、`us_filings.filings.filings` |
| GLEIF | `gleif.legal_entities.entities`、`gleif.legal_entities.registration_numbers` |
| Wikidata | `wikidata.items.external_ids` |

元データの利用規約に従います。

## テーブル

| テーブル | 内容 |
| --- | --- |
| `profile.companies` | 法人の基本情報・企業属性・上場情報・最新の売上高・人的資本。1 行が現存する 1 法人 |
| `profile.public_funds` | 法人が受け取った補助金と国の落札。1 行が 1 件 |
| `profile.financials` | 有報と訂正有報の財務の値と、EDINET で公表された日時。1 行が 1 書類 |
| `profile.company_indicators_by_city` | 市区町村ごとの法人数・上場企業・公的なお金・直近 1 年の新設と閉鎖。1 行が 1 市区町村 |
| `profile.company_pages` | 会社 1 社の決算・投資指標・大株主・補助金・国の事業からの受取・国の落札・提出書類。1 行が 1 社。日本の上場企業と国の事業の支出先、米国の SEC の提出者 |
| `profile.company_names` | `company_pages` の会社を名称・英語の名称・証券コードから検索するための一覧。1 行が 1 社 |
| `profile.company_rankings` | 売上高・営業利益・純利益・総資産・時価総額・従業員数・平均年間給与の順位表。1 行が国・指標・業種の組み合わせ 1 つで、上位 100 社を持つ |
| `profile.company_comparison` | 日本・米国・その他の国の会社の最新の決算を、報告の通貨・米ドル・円で並べた比較の表。1 行が 1 社 |
| `profile.industry_correspondences` | EDINET の業種と米国の SIC を共通の 30 業種に対応させた表 |
| `profile.company_relations` | 会社どうしの出資の関係（親会社と子会社・関連会社・大株主）。1 行が出資する側と出資される側の 1 組 |
| `profile.company_identifiers` | 会社を指す ID どうしの対応表（法人番号・CIK と、EDINET コード・証券コード・ティッカー・LEI・ISIN・ROR・Wikidata）。1 行が会社と ID 1 つの組 |

## 使い方

上場企業を平均年間給与の高い順に並べる:

```sql
SELECT legal_entity_number, name, city_and_county, market_segment,
       average_annual_salary, average_annual_salary_as_of,
       average_annual_salary_source_url
FROM company_profile.profile.companies
WHERE is_listed
ORDER BY average_annual_salary DESC NULLS LAST;
```

法人が受け取った公的なお金を日付順に見る:

```sql
SELECT event_date, fund_type, title, amount, issuer,
       source_table, source_record_id
FROM company_profile.profile.public_funds
WHERE legal_entity_number = '法人番号13桁'
ORDER BY event_date DESC NULLS LAST;
```

ある日の時点で公表済みだった決算の値を見る（後の訂正を混ぜない）:

```sql
SELECT period_end, disclosed_at, is_amendment, revenue, operating_income, net_income, source_url
FROM company_profile.profile.financials
WHERE legal_entity_number = '法人番号13桁'
  AND disclosed_at <= TIMESTAMP '2024-06-30 23:59:59'
  AND (superseded_at IS NULL OR superseded_at > TIMESTAMP '2024-06-30 23:59:59')
ORDER BY period_end;
```

市区町村ごとの企業数と公的なお金を比べる:

```sql
SELECT city_and_county, company_count, listed_company_count,
       listed_average_annual_salary_median,
       subsidy_total_amount, procurement_total_amount,
       new_company_count_last_year, closed_company_count_last_year
FROM company_profile.profile.company_indicators_by_city
WHERE prefecture_code = '13'
ORDER BY company_count DESC;
```

1 社の決算と国の事業からの受取を 1 行で見る（国と会社の ID で取得します。日本は法人番号、米国は CIK）:

```sql
SELECT name, name_en, financials[1] AS latest_financials,
       government_payment_fiscal_year, government_payment_count, government_payment_total_amount,
       government_payments
FROM company_profile.profile.company_pages
WHERE country = 'JP' AND company_id = '法人番号13桁';
```

1 社に出資している会社と、その会社が出資している会社を見る（信託口を除き、割合が 5% 以上）:

```sql
SELECT holder_name, investee_name, relation, ratio, period_end
FROM company_profile.profile.company_relations
WHERE '法人番号13桁' IN (holder_legal_entity_number, investee_legal_entity_number)
  AND NOT is_trust_account AND ratio >= 0.05
ORDER BY relation, ratio DESC;
```

## 作り方と注意

- `company_relations` は、有価証券報告書の「大株主の状況」と「関係会社の状況」を、提出者ごとに最新の年度だけ読みます。提出をやめた会社の関係も残るので、時点は `period_end` で確かめます
- `company_relations` の相手の法人番号は、書類に書かれた名前を現存する法人の商号と照合して付けます。法人格の略記（㈱ など）を戻し、かっこ書きと空白を除いた商号が同じ法人が 1 つだけならその法人にします（`match_method` が `name`）。複数あるときは、書類の住所の市区町村に本店のある法人が 1 つだけならその法人にします（`name_and_city`）
- `company_relations` の同じ 2 社の関係は 1 行にまとめます。`relation` は子会社、関連会社、大株主の順に強いものを入れ、議決権の割合と持株比率は別の列に残します
- `company_relations` の大株主のうち、名称に「信託口」などのかっこ書きがある行は `is_trust_account` が true です。信託銀行が名義人の株式で、多くの会社に出てきます

- `company_pages` の金額は報告された通貨のままで、換算していません。会計基準（Japan GAAP・US GAAP・IFRS）は決算の期ごとに持ちます
- `company_pages` の `investment_metrics`（株価・時価総額・PER・PBR など）は決算期末の時点の値で、今の株価の値ではありません。株価は有価証券報告書に書かれた PER から求めた概算です。`company_rankings` の `market_cap` も同じ値です
- `company_pages` の国の事業からの受取は、国から直接受け取った額と、ほかの団体を経由して受け取った額の合計です。直接の支出が予算と執行額の 3 倍を超える事業は合計に含めません
- `company_rankings` は会社ごとの最新の決算期の値を並べます。金額は換算せず、連結と単体・会計基準の違いはそろえていません。決算期・連結か・会計基準を 1 社ごとに持ちます
- 日本と米国の対応（`same_as`）は、Wikidata の 1 項目に法人番号と CIK が 1 つずつある会社だけです

- 母集団は `houjin_bangou.legal_entities.legal_entity_numbers` にある現存法人です
- 市区町村コードは 5 桁、全国地方公共団体コードは検査数字付きの 6 桁です
- 平均年間給与は EDINET の提出会社単体の値です
- 女性管理職比率は出典の単位をそろえた百分率です
- 元テーブルに時点がない値は、対応する `*_as_of` が NULL です
- EDINET のコードリストと開示書類から採用した値は、対応する `*_source_url` から原本を確認できます
- 補助金の合計額は、1 件でも金額が不明なら NULL です。補助金が 0 件のときだけ 0 です
- 補助金は gBizINFO、国の落札は調達ポータルから読みます。両方にある調達を重ねて数えないため、gBizINFO の調達テーブルは使いません
- Jグランツは補助金制度の公募情報で、受給法人・交付額・交付日を持たないため `public_funds` には使いません
- gBizINFO の補助金テーブルは原本 ID を持たないため、その行の `source_record_id` は NULL です
- 委託と研究費は、今回の入力元に受取法人・金額・日付を区分できるテーブルがないため収録していません
- 直近 1 年の新設は法人番号指定年月日、閉鎖は登記記録の閉鎖年月日で数えます。集計期間は `period_start` 以上 `period_end` 以下です

## 主要列の取得率

2026-11-08 に、`profile.companies` の母集団 5,021,418 法人に対する NULL でない値を集計しました。

| 列 | 取得行数 | 取得率 |
| --- | ---: | ---: |
| `city_code` | 5,011,691 | 99.81% |
| `capital_stock` | 4,735 | 0.09% |
| `employee_number` | 153,098 | 3.05% |
| `establishment_year` | 68,689 | 1.37% |
| `industry` | 155,314 | 3.09% |
| `listing_status` | 4,857 | 0.10% |
| `latest_net_sales` | 4,331 | 0.09% |
| `average_annual_salary` | 4,233 | 0.08% |
| `average_age` | 7,107 | 0.14% |
| `female_manager_ratio` | 32,834 | 0.65% |

## 訂正履歴

| 日付 | 対象 | 原因 | 影響行数 |
| --- | --- | --- | ---: |
| 2026-11-09 | `profile.companies` の市場区分・証券コード | EDINET が非上場でも、EDINET または MHLW の証券コード・市場区分を残していた | 44 |
| 2026-11-09 | `profile.companies.latest_net_sales_period` | 売上高を gBizINFO にフォールバックしても、期だけ EDINET を優先していた | 84 |
| 2026-11-09 | `profile.companies.subsidy_total_amount`、`profile.company_indicators_by_city.subsidy_total_amount` | 金額不明の補助金を合計から除外し、全件不明の法人を 0 円にしていた | 237 法人、153 市区町村 |
| 2026-11-09 | `profile.companies` の EDINET 由来の値 | 原本 URL の列がなかった | 6,965 |
| 2026-11-09 | 上場企業の市区町村コード取得率の試験 | 上場企業が 0 件のとき、比率が NULL になって試験が成功していた | データ行への影響なし |

## ファイルの分け方

DuckLake のカタログを読まずに Parquet を直接読んで法人番号から 1 行を引けるよう、表は毎回まるごと作り直し、行グループを 2,048 行にしています。法人の表（`profile.companies`）と財務の表（`profile.financials`）は法人番号の下 3 桁（`shard`）ごとのファイルに分け、ファイルの中は法人番号の順（財務は法人番号・決算期・公表日時の順）に並べています。

## ライセンス

このリポジトリのコードのライセンスは [MIT](LICENSE.md) です。データには適用されません。データの利用条件は、出典の説明を確認してください。

## 地域コードと表示名

[Ossie モデル](semantics/municipalities.ossie.yaml) に、`profile.company_indicators_by_city` から 自治体コードの台帳 `queria/lg_code` への参照を定義しています。`prefecture_code` は `main.prefectures.id`、`city_code` は `main.cities5.id`、`local_government_code` は `main.cities6.id` を参照します。

表示には台帳の `title` を使い、絞り込みには元のコードを使います。先頭のゼロを含む文字列のまま照合してください。過去の自治体など、指定した版の台帳にないコードは名称を補わずに残します。
