# Destination costs

The bundled assets/prices_snapshot.json defines the US scenario in USD. Supply the HTTPS endpoint at build time with --dart-define=WHATIF_PRICES_URL=https://your-domain.example/prices.json. Requests contain no user fields. Use a JSON object with version 1 and countries keyed by ISO3. Each row needs currency (destination ISO 4217), date (YYYY-MM-DD), source (display name or URL), and any subset of these positive numbers in local currency.

| Key | Unit |
|---|---|
| rent_center | monthly rent, one bedroom in the centre |
| rent_outside | monthly rent, one bedroom outside the centre |
| petrol_l | price of one litre |
| car_rental_day | daily price |
| car_rental_month | monthly price, otherwise 30 × daily |
| compact_car_buy | new Corolla-class car |

Missing values use the bundled US scenario multiplied by PA.NUS.PRVT.PLI / 100 and local currency per USD. A regional median is identified in the results. Missing conversion or index leaves dependent estimates unavailable. The savings calculation uses monthly after-tax income less the selected rent and user-entered regular costs. The fuel and rental examples are independent alternatives. Enter applicable running costs in other spending.

## Еженедельное обновление через GitHub

Загрузите содержимое WhatIf в корень публичного репозитория. Включите .github/workflows/update_prices.yml, scripts/update_prices.py, assets/countries.json и обе копии prices_snapshot.json. Ветка по умолчанию должна разрешать запись для github-actions[bot]. В Actions выберите Refresh destination prices → Run workflow. Расписание — понедельник 08:17 UTC.

В lib/expense_model.dart в PriceBook.endpoint замените <USER> и <REPO> на владельца и название репозитория, а main на имя основной ветки. Пересоберите Flutter. Проверить адрес можно в браузере без авторизации. Для другого адреса используйте --dart-define=WHATIF_PRICES_URL=... при сборке. Снимок в assets обновляется при следующей сборке. Установленное приложение загружает удалённый снимок при первом открытии личных возможностей за сеанс.

Для ручного обновления из корня проекта выполните python scripts/update_prices.py (Python 3.12+, стандартная библиотека). Скрипт выбирает последние положительные национальные цены petrol за литр в валюте каталога за последние 120 дней. Исходные даты сохранены. При сильном падении охвата обновление прерывается. При добавлении новых стран в CSV проверьте условия издателя и расширьте CODES и CREDITS. Для аренды и авто используется отдельная модель PriceBook.baseline в USD. Снимок формируется заново, ручные дополнения в нём будут перезаписаны.

Источник: PetrolCast (2026). PetrolCast fuel prices [Data set]. https://petrolcast.com
Данные и условия отдельных издателей: https://github.com/PetrolCast/fuel-prices#licence
Сборник CC BY 4.0 https://creativecommons.org/licenses/by/4.0/ . Выбраны национальные цены, заменены коды стран на ISO3, сохранены единицы и значения. Первичные источники указаны в каждой записи. Условия конкретных поставщиков приведены в README PetrolCast.
