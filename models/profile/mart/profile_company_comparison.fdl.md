---
$schema: https://fdl.queria.io/schemas/table/v1.json
table: profile.company_comparison
title:
  ja: 会社の比較
  en: Company comparison
description:
  ja: |-
    日本・米国・その他の国の会社を、最新の決算期の値で並べて比べるための表です。

    1 行が 1 社で、金額を報告の通貨・米ドル・円の 3 つで持ちます。ユーロ・ポンド・ルピーには、米ドルの値にレートの列を掛けて換算できます。

    - 日本は EDINET に有価証券報告書を出している上場企業、ほかは SEC に年次報告書を出していてティッカーのある会社です。米国以外の会社は、米国に開示している会社だけです
    - 日本と米国の両方に開示している会社は、日本の行だけを収録します
    - 金・原油・暗号資産などを持つだけの上場投資信託は収録していません
    - 会計基準（Japan GAAP・US GAAP・IFRS）の違いは調整していません。基準で定義が変わる営業利益より、売上高・純利益・自己資本のほうが、国をまたぐ比較に向きます

    換算の方法などの注意は、このテーブルのガイドにあります。
  en: |-
    Compares companies in Japan, the United States and other countries by their latest fiscal period.

    One row is one company, with amounts in the reporting currency, US dollars and yen. Multiply the US dollar amounts by the rate columns to get euros, pounds or rupees.

    - Japan covers listed companies that file annual securities reports on EDINET. Other rows are companies with a ticker that file annual reports with the SEC, so companies outside Japan and the United States are included only if they file in the United States
    - Companies that file in both Japan and the United States appear only once, as the Japanese row
    - Exchange-traded trusts that only hold gold, oil, crypto assets and the like are not included
    - Differences between accounting standards (Japan GAAP, US GAAP, IFRS) are not adjusted. Revenue, net income and owners' equity compare better across countries than operating income, whose definition varies by standard

    See the guide of this table for how amounts are converted.
primary_key: [page_key]
sources: [disclosure2, edgar, bis, wikidata]
columns:
  - name: page_key
    title:
      ja: キー
      en: Key
    description:
      ja: company_pages の page_key と同じ値
      en: Same value as page_key in company_pages
  - name: country
    title:
      ja: ID の国
      en: Country of the ID
    description:
      ja: company_id を付けた国。JP か US。本社の国は headquarters_country_code
      en: "Country that assigned company_id: JP or US. See headquarters_country_code for where the head office is"
    entity: country
    dimension: categorical
  - name: company_id
    title:
      ja: 会社の ID
      en: Company ID
    description:
      ja: JP は 13 桁の法人番号、US は 10 桁の CIK
      en: 13-digit corporate number for JP, 10-digit CIK for US
  - name: headquarters_country_code
    title:
      ja: 本社の国
      en: Country of head office
    description:
      ja: ISO 3166-1 の 2 文字。JP の行はすべて JP。US の行は SEC に届け出た主な事業所の国
      en: 2 letters of ISO 3166-1. Always JP for JP rows; for US rows, the country of the business address registered with the SEC
    entity: country
    dimension: categorical
  - name: same_as_page_key
    title:
      ja: 米国側の同じ会社
      en: Same company in the US
    description:
      ja: 日本と米国の両方に開示している会社の、company_pages での米国の行のキー
      en: For companies that file in both Japan and the United States, the key of the US row in company_pages
  - name: name
    title:
      ja: 名称
      en: Name
  - name: name_en
    title:
      ja: 英語の名称
      en: English name
  - name: ticker
    title:
      ja: 証券コード・ティッカー
      en: Securities code or ticker
  - name: is_listed
    title:
      ja: 上場
      en: Listed
    description:
      ja: 米国の店頭（OTC）だけで取引されている会社は false
      en: false for companies traded only over the counter (OTC) in the United States
  - name: industry
    title:
      ja: 元の業種
      en: Original industry
    description:
      ja: JP は EDINET の業種、US は SIC の分類名
      en: EDINET industry for JP, SIC description for US
    dimension: categorical
  - name: industry_group
    title:
      ja: 共通の業種
      en: Common industry
    description:
      ja: EDINET の業種と SIC を同じ 30 の区分に対応させたもの。対応は industry_correspondences にあります
      en: EDINET industries and SIC codes mapped to the same 30 groups. The mapping is in industry_correspondences
    dimension: categorical
  - name: industry_group_name
    title:
      ja: 共通の業種の名前
      en: Name of common industry
    dimension: categorical
  - name: industry_group_name_en
    title:
      ja: 共通の業種の英語の名前
      en: English name of common industry
    dimension: categorical
  - name: period_start
    title:
      ja: 期首
      en: Period start
  - name: period_end
    title:
      ja: 期末
      en: Period end
  - name: accounting_standard
    title:
      ja: 会計基準
      en: Accounting standard
    description:
      ja: Japan GAAP・IFRS・US GAAP
      en: Japan GAAP, IFRS or US GAAP
    dimension: categorical
  - name: is_consolidated
    title:
      ja: 連結
      en: Consolidated
    description:
      ja: US の行は NULL
      en: NULL for US rows
  - name: currency
    title:
      ja: 報告の通貨
      en: Reporting currency
    description:
      ja: ISO 4217 の 3 文字
      en: 3 letters of ISO 4217
    dimension: categorical
  - name: usd_average_rate
    title:
      ja: 期間の平均レート
      en: Average rate of the period
    description:
      ja: 1 米ドルに当たる報告の通貨の額。月平均の、期間の月の平均
      en: Reporting currency per US dollar. Mean of the monthly averages over the period
  - name: usd_closing_rate
    title:
      ja: 期末のレート
      en: Closing rate
    description:
      ja: 1 米ドルに当たる報告の通貨の額。期末の月の月末の値
      en: Reporting currency per US dollar at the end of the month of the period end
  - name: usd_jpy_average_rate
    title:
      ja: 円の期間の平均レート
      en: Average yen rate of the period
    description:
      ja: 1 米ドルに当たる円
      en: Yen per US dollar
  - name: usd_jpy_closing_rate
    title:
      ja: 円の期末のレート
      en: Closing yen rate
    description:
      ja: 1 米ドルに当たる円
      en: Yen per US dollar
  - name: usd_eur_average_rate
    title:
      ja: ユーロの期間の平均レート
      en: Average euro rate of the period
    description:
      ja: 1 米ドルに当たるユーロ
      en: Euros per US dollar
  - name: usd_eur_closing_rate
    title:
      ja: ユーロの期末のレート
      en: Closing euro rate
    description:
      ja: 1 米ドルに当たるユーロ
      en: Euros per US dollar
  - name: usd_gbp_average_rate
    title:
      ja: ポンドの期間の平均レート
      en: Average pound rate of the period
    description:
      ja: 1 米ドルに当たるポンド
      en: Pounds per US dollar
  - name: usd_gbp_closing_rate
    title:
      ja: ポンドの期末のレート
      en: Closing pound rate
    description:
      ja: 1 米ドルに当たるポンド
      en: Pounds per US dollar
  - name: usd_inr_average_rate
    title:
      ja: ルピーの期間の平均レート
      en: Average rupee rate of the period
    description:
      ja: 1 米ドルに当たるルピー
      en: Rupees per US dollar
  - name: usd_inr_closing_rate
    title:
      ja: ルピーの期末のレート
      en: Closing rupee rate
    description:
      ja: 1 米ドルに当たるルピー
      en: Rupees per US dollar
  - name: revenue
    title:
      ja: 売上高
      en: Revenue
    description:
      ja: 報告の通貨
      en: In the reporting currency.
  - name: revenue_usd
    title:
      ja: 米ドル換算の売上高
      en: Revenue in USD
  - name: revenue_jpy
    title:
      ja: 円換算の売上高
      en: Revenue in JPY
  - name: operating_income
    title:
      ja: 営業利益
      en: Operating income
    description:
      ja: 報告の通貨。営業利益を表示しない会社（銀行・保険会社や、米国の製薬会社の多く）は NULL
      en: In the reporting currency. NULL for companies that do not present operating income, such as banks, insurers and many US pharmaceutical companies
  - name: operating_income_usd
    title:
      ja: 米ドル換算の営業利益
      en: Operating income in USD
  - name: operating_income_jpy
    title:
      ja: 円換算の営業利益
      en: Operating income in JPY
  - name: net_income
    title:
      ja: 純利益
      en: Net income
    description:
      ja: 報告の通貨。親会社の株主に帰属する純利益
      en: In the reporting currency. Net income attributable to owners of the parent
  - name: net_income_usd
    title:
      ja: 米ドル換算の純利益
      en: Net income in USD
  - name: net_income_jpy
    title:
      ja: 円換算の純利益
      en: Net income in JPY
  - name: research_and_development_expenses
    title:
      ja: 研究開発費
      en: Research and development expenses
    description:
      ja: 報告の通貨
      en: In the reporting currency.
  - name: research_and_development_expenses_usd
    title:
      ja: 米ドル換算の研究開発費
      en: Research and development expenses in USD
  - name: research_and_development_expenses_jpy
    title:
      ja: 円換算の研究開発費
      en: Research and development expenses in JPY
  - name: total_assets
    title:
      ja: 総資産
      en: Total assets
    description:
      ja: 報告の通貨
      en: In the reporting currency.
  - name: total_assets_usd
    title:
      ja: 米ドル換算の総資産
      en: Total assets in USD
  - name: total_assets_jpy
    title:
      ja: 円換算の総資産
      en: Total assets in JPY
  - name: owners_equity
    title:
      ja: 自己資本
      en: Owners' equity
    description:
      ja: 報告の通貨。親会社の株主に帰属する持分
      en: In the reporting currency. Equity attributable to owners of the parent
  - name: owners_equity_usd
    title:
      ja: 米ドル換算の自己資本
      en: Owners' equity in USD
  - name: owners_equity_jpy
    title:
      ja: 円換算の自己資本
      en: Owners' equity in JPY
  - name: market_cap
    title:
      ja: 時価総額
      en: Market capitalization
    description:
      ja: 報告の通貨。決算期末の時点の概算。JP は有価証券報告書の PER か株主総利回りから求めた株価、US は us_filings の company_market_caps の値
      en: In the reporting currency. Approximate value at the period end. JP uses the share price derived from the PER or total shareholder return in the annual securities report; US uses company_market_caps in us_filings
  - name: market_cap_usd
    title:
      ja: 米ドル換算の時価総額
      en: Market capitalization in USD
  - name: market_cap_jpy
    title:
      ja: 円換算の時価総額
      en: Market capitalization in JPY
  - name: operating_margin
    title:
      ja: 営業利益率
      en: Operating margin
    description:
      ja: operating_income / revenue
      en: operating_income / revenue
  - name: net_margin
    title:
      ja: 純利益率
      en: Net margin
    description:
      ja: net_income / revenue
      en: net_income / revenue
  - name: roe
    title:
      ja: ROE
      en: ROE
    description:
      ja: 純利益を期首と期末の自己資本の平均で割った値。0.1 なら 10%。期末か平均の自己資本が 0 以下の会社は空
      en: Net income divided by the average of owners' equity at the beginning and end of the period. 0.1 means 10%. Empty when the ending or average owners' equity is zero or negative
  - name: equity_ratio
    title:
      ja: 自己資本比率
      en: Equity ratio
    description:
      ja: owners_equity / total_assets
      en: owners_equity / total_assets
  - name: revenue_growth
    title:
      ja: 増収率
      en: Revenue growth
    description:
      ja: 報告の通貨で、同じ書類に載った前期の売上高と比べた値。期間が 1 年でない決算期は NULL
      en: Compared with the previous period in the same filing, in the reporting currency. NULL when the period is not one year
  - name: revenue_growth_3y
    title:
      ja: 3 年間の年平均の増収率
      en: 3-year annual revenue growth
    description:
      ja: 報告の通貨で、3 期前の売上高と比べた年率。その間に会計基準・通貨・連結か単体かが替わった会社は NULL
      en: Annual rate compared with revenue three periods earlier, in the reporting currency. NULL if the accounting standard, currency or consolidation differs
  - name: per
    title:
      ja: PER
      en: PER
    description:
      ja: 決算期末の時点の概算。US は market_cap / net_income で、赤字と期間が 1 年でない決算期は NULL
      en: Approximate value at the period end. For US, market_cap / net_income; NULL for a loss or when the period is not one year
  - name: pbr
    title:
      ja: PBR
      en: PBR
    description:
      ja: 決算期末の時点の概算。US は market_cap / owners_equity で、自己資本が 0 以下の会社は NULL
      en: Approximate value at the period end. For US, market_cap / owners_equity; NULL when owners' equity is zero or negative
  - name: dividend_yield
    title:
      ja: 配当利回り
      en: Dividend yield
    description:
      ja: 決算期末の時点の概算。JP だけ
      en: Approximate value at the period end. JP only
  - name: number_of_employees
    title:
      ja: 従業員数
      en: Number of employees
    description:
      ja: JP だけ
      en: JP only
  - name: source_url
    title:
      ja: 決算の書類
      en: Filing
    description:
      ja: EDINET か EDGAR の書類のページ
      en: Page of the filing on EDINET or EDGAR
---
# 会社の比較の読み方

## 換算

為替レートは、国際決済銀行（BIS）の対米ドルの月ごとの統計です。使ったレートは `usd_average_rate` などの列にあります。

- 売上高・営業利益・純利益・研究開発費は、決算の期間に入る月の、月平均レートの平均で換算します
- 総資産・自己資本・時価総額は、期末の月の月末のレートで換算します
- アルゼンチン・トルコ・ベネズエラの通貨は、期間の値も期末のレートで換算します。超インフレの国の財務諸表は期末の貨幣価値で書かれるためです（IAS 21 の 42 項）

ユーロ・ポンド・ルピーの値は、米ドルの値にレートを掛けて出します。期間の値には平均レート、期末の値には期末のレートを使います。

```sql
SELECT name, revenue_usd * usd_eur_average_rate AS revenue_eur, total_assets_usd * usd_eur_closing_rate AS total_assets_eur
FROM company_profile.profile.company_comparison;
```

増収率は、為替の動きが混ざらないように、報告の通貨の売上高で計算しています。

## 比べるときの注意

- 決算期の終わりは会社ごとに違います。最新の決算期が、全体でいちばん新しい決算期の 2 年前より古い会社は収録していません。`period_end` で範囲をそろえてください
- 値は会社が書類に書いたままです。千の単位を誤って 1,000 倍の値を書いた書類や、暗号資産の売買額を売上高にしている会社があります。`source_url` の書類で確かめてください
- 時価総額・PER・PBR は決算期末の時点の概算で、今の株価の値ではありません。日本の会社は、有価証券報告書に 5 期続けて PER が書かれていないなど株価を求められないとき、ほかの会社は株価か株数の分からない種類の株があるときに空です
- 持株会社への移行などで SEC の番号（CIK）が変わり、新しい番号の年次報告書がまだない会社は、前の番号で出した年次報告書の値です（us_filings の companies の predecessor_cik で決めています）
- 銀行と保険会社の売上高は、国によって範囲が違います。日本は経常収益です

## 同じ業種で並べる例

```sql
SELECT name, headquarters_country_code, round(revenue_usd / 1e9, 1) AS revenue_billion_usd, net_margin, roe, period_end
FROM company_profile.profile.company_comparison
WHERE industry_group = 'pharmaceuticals'
ORDER BY revenue_usd DESC NULLS LAST
LIMIT 20;
```
