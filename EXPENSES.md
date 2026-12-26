# Destination costs

The offline snapshot in assets/prices_snapshot.json contains local observations. PriceBook.baseline defines the US scenario in USD. Supply the HTTPS endpoint at build time with --dart-define=WHATIF_PRICES_URL=https://your-domain.example/prices.json. Requests contain no user fields. Use a JSON object with version 1 and countries keyed by ISO3. Each row needs the destination currency (ISO 4217). Fuel, observed rents and car hire need a date (YYYY-MM-DD) and source. Food, meals, city fares and mapped routes each have their own observation dates.

| Key | Unit |
|---|---|
| rent_center | monthly rent, one bedroom in the centre |
| rent_outside | monthly rent, one bedroom outside the centre |
| monthly_groceries | one person per month in local currency, optional |
| casual_meal | one meal in local currency, meal_date / meal_city / meal_source |
| transit_single_ticket | one ride, local currency, transit_single_ticket_date |
| transit_pass_month | monthly pass, local currency, transit_pass_month_date |
| food_pli | food price ratio, USA = 1, food_year |
| transit_tier | mapped country network type, transit_counts and transit_checked |
| petrol_l | price of one litre |
| car_rental_day | daily price |
| car_rental_month | monthly price, otherwise 30 × daily |

Missing values use the bundled US scenario multiplied by PA.NUS.PRVT.PLI / 100 and local currency per USD. A regional median is identified in the results. Missing conversion or index leaves dependent estimates unavailable. Car purchase estimates use USD 24,000 for new and USD 13,500 for used (about five years old). Multiply by clamp(0.65 + 0.35 × PLI / 100, 0.78, 1.60), apply USD floors of 18,500 and 8,500 respectively, then convert to local currency. The badge divides price by monthly income. The bar shows the fraction of the price covered by one monthly income. Savings time rounds up to whole months at 25% of income. Prices within one monthly income get a separate label.

## Еженедельное обновление через GitHub

Загрузите содержимое WhatIf в корень публичного репозитория. Включите .github/workflows/update_prices.yml, scripts/update_prices.py, assets/countries.json и обе копии prices_snapshot.json. Ветка по умолчанию должна разрешать запись для github-actions[bot]. В Actions выберите Refresh destination prices → Run workflow. Расписание — понедельник 08:17 UTC.

В lib/expense_model.dart в PriceBook.endpoint замените <USER> и <REPO> на владельца и название репозитория, а main на имя основной ветки. Пересоберите Flutter. Проверить адрес можно в браузере без авторизации. Для другого адреса используйте --dart-define=WHATIF_PRICES_URL=... при сборке. Снимок в assets обновляется при следующей сборке. Установленное приложение загружает удалённый снимок при первом открытии личных возможностей за сеанс.

Для ручного обновления из корня проекта выполните python scripts/update_prices.py (Python 3.12+, стандартная библиотека). Скрипт выбирает последние положительные национальные цены petrol за литр в валюте каталога за последние 120 дней. Исходные даты сохранены. При сильном падении охвата обновление прерывается. При добавлении новых стран в CSV проверьте условия издателя и расширьте CODES и CREDITS. Для аренды и авто используется отдельная модель PriceBook.baseline в USD. Снимок формируется заново, ручные дополнения в нём будут перезаписаны.

Источник: PetrolCast (2026). PetrolCast fuel prices [Data set]. https://petrolcast.com
Данные и условия отдельных издателей: https://github.com/PetrolCast/fuel-prices#licence
Сборник CC BY 4.0 https://creativecommons.org/licenses/by/4.0/ . Выбраны национальные цены, заменены коды стран на ISO3, сохранены единицы и значения. Первичные источники указаны в каждой записи. Условия конкретных поставщиков приведены в README PetrolCast.

## Питание и транспорт

Еженедельная точка входа — python scripts/update_prices.py. Для пересборки с кэшем без обращения к Overpass добавьте --cached-routes. Скрипты используют только стандартную библиотеку. Тесты запускаются командой python -m unittest discover -s scripts -p "test_price*.py". График GitHub Actions — каждый понедельник 08:17 UTC. На диске лежат две одинаковые копии JSON. Версия формата 1, ключи стран ISO3. Скрипт сохраняет прежние значения независимо для каждого источника и периода. При смене валюты денежную запись нужно получать заново.

### Продукты и кафе

Справочник World Bank ICP 2021, источник 90, категория 1101000 (food and non-alcoholic beverages), PX.WL. https://databank.worldbank.org/source/icp-2021/
Для каждого наблюдения берётся отношение к США того же года. Указан год исследования food_year, а не дата работы GitHub. Если собственного ряда нет, используется помеченная медиана региона из каталога (минимум три наблюдения одного года, хранятся food_region и food_sample). Расчётные значения исключаются из выборки. Американские ориентиры в USD: 385 × (0.25 + 0.75 × food_pli) и 18 × (0.15 + 0.85 × food_pli). Для конвертации нужен курс. Наблюдения monthly_groceries и casual_meal задаются непосредственно в валюте страны. Поле meal_city обозначает конкретный город. На кафе отводится 10% месячного дохода, количество целых обедов округляется вниз.

### Цены отдельных городов

Из https://costcompass.net/data/prices.csv берутся наблюдаемые цены обеда, разовой поездки и месячного проездного. Атрибуция — CostCompass (https://costcompass.net/data), CC BY 4.0 https://creativecommons.org/licenses/by/4.0/ . Изменения — выбор города, фильтрация, пересчёт USD в валюту справочника через ExchangeRate-API https://www.exchangerate-api.com . Дата наблюдения и дата пересчёта независимы. Входной ряд ограничен 120 сутками, котировка USD — семью днями. Предыдущая запись при недоступности источника остаётся со своей датой. Приоритет имеет город с обоими тарифами, далее предыдущий город и более свежая пара. Обед выбирается независимо. Диапазоны в USD: поездка 0.01–30, месяц 1–600, обед 0.10–150. Сравниваются поездки в одном городе, тарифные зоны и льготы пользователь уточняет у оператора. При равной сумме проездной становится дешевле со следующей поездки.

### Маршрутная сеть

Источник © OpenStreetMap contributors, ODbL https://www.openstreetmap.org/copyright . Данные маршрутов в data/transit_cache.json распространяются на условиях ODbL. Обрабатываются группы из четырёх стран по ISO 3166-1. Кэш — 84 дня, пауза 12 секунд между группами. При 429 сбор останавливается до следующего запуска. При пропуске границы уровня 2 выполняется проверка административной территории с тем же ISO2. Ошибка, неоднозначная граница и неполный ответ не означают нулевого числа маршрутов. Статистика считает отношения type=route. Отдельные направления могут давать несколько записей. Это оценка наличия сети, а не расписание движения или доказательство отсутствия автобусов.

При наличии хотя бы одной линии метро или трамвая и 50 автобусных отношений используются базы 78 и 2.75 USD, умноженные на индекс частного потребления / 100 и местный курс за доллар. При 2–9 автобусных отношениях без электротранспорта применяется ориентир 1.20 USD за поездку. При 0–1 отношениях модельные цены не выводятся. Промежуточные сети показывают только известные городские тарифы. Опубликованные тарифы приоритетны. Порог выгодности равен floor(проездной / билет) + 1.

Коды ISO2 и ISO3 в scripts/iso_codes.json извлечены из https://github.com/mledoze/countries (ODbL). Метаданные Всемирного банка загружаются дополнительно.
