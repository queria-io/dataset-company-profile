{# bis.statistics.us_dollar_exchange_rates を読む。Queria の公開データセットの表をこのデータセットの raw とみなす。
   月の値だけを、通貨ごとに 1 行にする。ユーロはユーロ圏 (XM) の行を使う #}

select
    currency_code,
    period_start as month,
    any_value(value order by area_code) filter (where collection = 'average') as average_rate,
    any_value(value order by area_code) filter (where collection = 'end_of_period') as closing_rate
from bis.statistics.us_dollar_exchange_rates
where frequency = 'monthly' and (currency_code <> 'EUR' or area_code = 'XM')
group by currency_code, period_start
