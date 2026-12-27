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
