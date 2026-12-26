# 会社の比較の読み方

## 換算

為替レートは、国際決済銀行（BIS）の対米ドルの月ごとの統計です。使ったレートは `usd_average_rate` などの列にあります。どの通貨の列も、米ドルを経由して同じ方法で計算しています。

- 売上高・営業利益・純利益・研究開発費は、決算の期間に入る月の、月平均レートの平均で換算します
- 総資産・自己資本・時価総額は、期末の月の月末のレートで換算します
- アルゼンチン・トルコ・ベネズエラの通貨は、期間の値も期末のレートで換算します。超インフレの国の財務諸表は期末の貨幣価値で書かれるためです（IAS 21 の 42 項）

増収率は、為替の動きが混ざらないように、報告の通貨の売上高で計算しています。

## 比べるときの注意

- 決算期の終わりは会社ごとに違います。最新の決算期が、全体でいちばん新しい決算期の 2 年前より古い会社は収録していません。`period_end` で範囲をそろえてください
- 値は会社が書類に書いたままです。千の単位を誤って 1,000 倍の値を書いた書類や、暗号資産の売買額を売上高にしている会社があります。`source_url` の書類で確かめてください
- 銀行と保険会社の売上高は、国によって範囲が違います。日本は経常収益です

## 同じ業種で並べる例

```sql
SELECT name, headquarters_country_code, round(revenue_usd / 1e9, 1) AS revenue_billion_usd, net_margin, roe, period_end
FROM company_profile.profile.company_comparison
WHERE industry_group = 'pharmaceuticals'
ORDER BY revenue_usd DESC NULLS LAST
LIMIT 20;
```
