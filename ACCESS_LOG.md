# Проверка доступа — 25 декабря 2026, Australia/Sydney

| Источник и адрес | Способ | Результат |
|---|---|---|
| `https://api.worldbank.org/v2/country/AUS/indicator/PA.NUS.PRVT.PP?format=json` | Node fetch | `ENOTFOUND`: имя хоста не разрешилось в сетевом окружении процесса. |
| `https://api.worldbank.org/v2/en/indicator/PA.NUS.PRVT.PP?downloadformat=csv` | Node fetch и веб-инструмент | Node: `ENOTFOUND`; веб-инструмент не открыл URL. Файл ZIP не получен. |
| `https://databankfiles.worldbank.org/public/ddpext_download/WDI_CSV.zip` | Node fetch | `ENOTFOUND`; полный архив WDI не получен. |
| `https://data.worldbank.org/indicator/PA.NUS.PRVT.PLI` | Веб-поиск официальной страницы | Получены индексированные строки с годами и значениями по 11 странам. Это поисковая копия, не прямая API-выгрузка; возможны задержка и пересмотр. Прямое открытие веб-инструментом завершилось ошибкой. |
| `https://databank.worldbank.org/id/76fd5004` | Веб-поиск и прямое открытие | Поиск нашёл описание ICP 2021 и экспорт CSV; прямое открытие не удалось. Выгрузка не получена. |
| `https://hdr.undp.org/sites/default/files/2026_HDR/HDR26_Composite_indices_complete_time_series.csv` | Node fetch и веб-инструмент | `ENOTFOUND` и ошибка открытия; полный CSV не получен. Официальная страница загрузки и PDF-таблица доступны поиску. |
| `https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml` и `https://www.ecb.europa.eu/stats/eurofxref/eurofxref.csv` | Node fetch / веб-инструмент | `ENOTFOUND` для XML; веб-инструмент не открыл XML и CSV. |
| `https://www.ecb.europa.eu/stats/shared/pdf/eurofxref.pdf?573149fd4bbf45bfc86584a34120f85c=` | Веб-поиск и открытие PDF | Таблица на 24 декабря 2026 успешно прочитана; вручную сохранены 8 нужных котировок к EUR. Это выборка, не скачанный оригинальный PDF. |
| `https://api.frankfurter.dev/v1/latest?base=AUD` | Node fetch | `ENOTFOUND`. Ответ API и текущие котировки не получены. |
| `https://data-explorer.oecd.org/vis?df%5Bag%5D=OECD.WISE.INE&df%5Bds%5D=DisseminateFinalDMZ&df%5Bid%5D=DSD_WISE_IDD%40DF_IDD&dq=.A.INC_DISP.MEDIAN.XDC_HH_EQ....&pd=%2C&to%5BTIME_PERIOD%5D=false&vw=tb` | Веб-поиск официальной таблицы | Проверены название ряда и возможность экспорта CSV; файл и значения ряда не получены. Методика дополнительно проверена в OECD IDD metadata. |

Причина в пределах наблюдаемого: процесс не смог разрешить доменные имена через DNS. Это может быть следствием ограничений среды или её сетевой конфигурации; конкретную системную причину установить не удалось. Веб-поисковый инструмент имеет иной канал и открыл некоторые страницы и PDF. Никаких выводов о том, что данные не существуют или сайты недоступны пользователю, это не даёт.
