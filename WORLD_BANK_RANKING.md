# Глобальный рейтинг стран

Модуль Node.js 20+ объединяет World Bank WDI и OWID ERA5 без ключей. Запускается отдельно от Flutter и не меняет базу приложения.

## Запуск

Из папки WhatIf:

```powershell
node scripts/world_bank_ranking.mjs
node scripts/world_bank_ranking.mjs --sort population
node scripts/world_bank_ranking.mjs --sort life_expectancy --from 2020 --to 2026 --refresh --no-stale
node --test test/world_bank_ranking.test.mjs
```

По умолчанию сортировка по `gdp_per_capita_ppp`. Любое поле `metrics` можно использовать в `--sort`. Флаги `--output` и `--cache-dir` меняют пути. `--help` выводит список полей. При наличии поддержки Node использует системное хранилище доверенных сертификатов.

## Результат

Создаются `data/countries_global_ranking.json` и файл `.meta.json` рядом с ним. Массив содержит `rank`, `iso3`, `name`, `region`, `metrics` и `data_years`. Годы выбираются независимо для каждого показателя. При отсутствии данных значение и год равны null. Страны без выбранного показателя идут в конец. Их порядковый номер обозначает позицию в файле. При равенстве используется код страны. Исключаются агрегаты с region.id = NA. Классификация Всемирного банка включает некоторые территории.

| Поле | Единицы и источник |
| --- | --- |
| gdp | WDI NY.GDP.MKTP.CD, текущие US$ |
| gdp_per_capita_ppp | WDI NY.GDP.PCAP.PP.CD, текущие международные доллары |
| population | WDI SP.POP.TOTL, человек |
| life_expectancy | WDI SP.DYN.LE00.IN, лет при рождении |
| crime_homicide_rate | WDI VC.IHR.PSRC.P5, умышленные убийства на 100 000 человек, один вид преступности |
| price_level_index | WDI PA.NUS.GDP.PLI, уровень цен ВВП. Исходное значение США = 100 делится на 100, итог США = 1 |
| consumption_per_capita | WDI NE.CON.PRVT.PC.KD, потребление на человека в постоянных US$ 2015 |
| gni_per_capita | WDI NY.GNP.PCAP.CD, ВНД на человека по методу Atlas, текущие US$ |
| avg_annual_temp_c | OWID ERA5, °C, среднее 12 месяцев с одинаковым весом |
| estimated_monthly_cost_usd | условный сценарий 2500 × price_level_index, округлённый до US$/месяц |

Температура берётся за последний полный год каждой страны не позднее `--to`. Нижняя граница `--from` относится к WDI и не отбрасывает старую температуру, если более свежего полного года нет. Нужны 12 различных месяцев. Годы с противоречивыми дубликатами исключаются. Средняя по стране скрывает региональные и сезонные различия.

**Условный бюджет** использует произвольную базу 2500 US$ и индекс цен всего ВВП. Это иллюстрация формулы, которая не измеряет аренду и расходы конкретной семьи. Не используйте её как персональный прогноз или подтверждённую стоимость жизни. Год сценария совпадает с годом индекса цен.

Запрошенный код PA.NUS.PPPC.RF при проверке API source=2 вернул ошибку 120. Использован действующий PA.NUS.GDP.PLI с нормализацией шкалы. Значение США в проверенной выгрузке равно 100 до деления.

## Кэш и ошибки

Полные страницы WB сохраняются в `data/cache/world-bank`. Исходный CSV OWID и контрольная сумма сохраняются в подкаталоге `owid`. Срок свежести кэша 24 часа. При сбое сети возможен откат к старому кэшу с предупреждением в метаданных. `--no-stale` запрещает откат, `--refresh` принудительно запрашивает данные. Без пригодного кэша загрузка завершается с ошибкой. Частичная выгрузка не заменяет итоговый рейтинг.

## Источники

- [Метаданные стран](https://api.worldbank.org/v2/country?format=json&per_page=500)
- [World Development Indicators](https://databank.worldbank.org/source/world-development-indicators), API v2, source=2
- [Методика индекса цен ВВП](https://databank.worldbank.org/metadataglossary/world-development-indicators/series/PA.NUS.PPPC.RF/1000)
- [OWID Average monthly surface temperature](https://ourworldindata.org/grapher/average-monthly-surface-temperature), Contains modified Copernicus Climate Change Service information (ERA5).

При публикации сохраняйте атрибуцию, годы и условия исходных источников. Рейтинг сортирует выбранную метрику и не оценивает качество жизни в целом.

