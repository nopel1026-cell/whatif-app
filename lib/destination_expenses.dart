// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'expense_model.dart';
import 'financial_models.dart';
import 'comparison_data.dart';

class DestinationExpenses extends StatelessWidget {
  final String iso, code, name;
  final bool russian, loading;
  final double? income;

  final ComparisonData? db;
  final CurrencyRates? rates;
  final PriceBook? snapshot;
  final Future<(PriceBook, PriceBook)> books;
  const DestinationExpenses(
      {super.key,
      this.snapshot,
      required this.iso,
      required this.code,
      required this.name,
      required this.russian,
      required this.loading,
      required this.income,
      required this.db,
      required this.rates,
      required this.books});
  String t(String en, String ru) => russian ? ru : en;
  String numText(double x, [int precision = 2]) {
    final parts = x.toStringAsFixed(precision).split('.');
    return parts.first.replaceAllMapped(
            RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => russian ? ' ' : ',') +
        (parts.length == 1 ? '' : (russian ? ',' : '.') + parts.last);
  }

  String money(double x) => numText(x) + ' ' + code;
  @override
  Widget build(BuildContext context) => FutureBuilder<(PriceBook, PriceBook)>(
      initialData: snapshot == null ? null : (snapshot!, snapshot!),
      future: books,
      builder: (_, snap) {
        if (snap.hasError && snapshot == null)
          return Text(
              t('Price guide unavailable', 'Справочник цен недоступен'));
        if (!snap.hasData) return const LinearProgressIndicator();
        final books = snap.data ?? (snapshot!, snapshot!);
        final q = books.$1.quote(iso, code, db, rates, books.$2);

        final income = this.income;
        final price = db?.display('PA.NUS.PRVT.PLI', iso);
        final living = DailyCosts.calculate(
            books.$1.entries[iso],
            books.$2.entries[iso],
            code,
            code == 'USD' ? 1 : rates?.convert(1, 'USD', code),
            iso == 'USA'
                ? 1
                : price == null || price.value <= 0
                    ? null
                    : price.value / 100);
        final rate = rates;
        final usesModel = q.direct.length < 5 || q.newCar != null;
        final missing = t('Unavailable', 'Нет данных');
        Widget tile(IconData icon, String title, List<Widget> items) =>
            Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: const Color(0xffcce6f5)),
                    borderRadius: BorderRadius.circular(20)),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        Icon(icon, color: const Color(0xff1277a0)),
                        const SizedBox(width: 9),
                        Expanded(
                            child: Text(title,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                    color: Color(0xff15516e))))
                      ]),
                      ...items
                    ]));
        Widget carTile(bool used, double? amount) {
          final plan = CarAffordability.calculate(amount, income);
          final color =
              used ? const Color(0xff137568) : const Color(0xff10699f);
          return tile(
              used
                  ? Icons.time_to_leave_outlined
                  : Icons.directions_car_outlined,
              used
                  ? t('Used compact car (5-year-old Corolla class)',
                      'Подержанный компактный автомобиль (класс Corolla, 5 лет)')
                  : t('New compact car (Toyota Corolla class)',
                      'Новый компактный автомобиль (класс Toyota Corolla)'),
              [
                const SizedBox(height: 14),
                Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Text(amount == null ? missing : money(amount),
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 19,
                              color: Color(0xff123f5a))),
                      if (plan != null)
                        Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                                color: used
                                    ? const Color(0xffe2f6f0)
                                    : const Color(0xffe1f3ff),
                                borderRadius: BorderRadius.circular(18)),
                            child: Text(
                                numText(plan.incomeMonths, 1) +
                                    t(' mo. income', ' мес. дохода'),
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: color)))
                    ]),
                if (amount != null)
                  Text(
                      used
                          ? t('Model estimate · ~5 years old',
                              'Модельная оценка · около 5 лет')
                          : t('Model estimate · New vehicle',
                              'Модельная оценка · новый автомобиль'),
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xff526e80))),
                if (plan != null) ...[
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                      value: plan.coveredByOneMonth,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(8),
                      color: color,
                      backgroundColor: const Color(0xffe7eff5),
                      semanticsLabel: t('Price covered by one month of income',
                          'Доля цены, которую покрывает месячный доход')),
                  const SizedBox(height: 8),
                  Text(
                      plan.incomeMonths <= 1
                          ? t('Affordable within 1 month of income',
                              'Цена в пределах одного месячного дохода')
                          : '~' +
                              plan.monthsToBuy.toString() +
                              t(' months to buy (saving 25% of income)',
                                  ' мес. до покупки (откладывая 25% дохода)'),
                      style: const TextStyle(
                          color: Color(0xff244d65),
                          fontWeight: FontWeight.w600))
                ]
              ]);
        }

        Widget line(String id, String label, double? value) {
          final share = income == null || income <= 0 || value == null
              ? null
              : value / income;
          final color = share == null || share < .30
              ? const Color(0xff198268)
              : share <= .50
                  ? const Color(0xffbc7510)
                  : const Color(0xffb54a40);
          return Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(label,
                        style: const TextStyle(color: Color(0xff496579))),
                    Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 6,
                        children: [
                          Text(value == null ? missing : money(value),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 17,
                                  color: Color(0xff123f5a))),
                          if (share != null)
                            Text(
                                numText(share * 100, share < .001 ? 3 : 1) +
                                    '%',
                                style: TextStyle(
                                    color: color, fontWeight: FontWeight.bold))
                        ]),
                    if (share != null) ...[
                      const SizedBox(height: 5),
                      LinearProgressIndicator(
                          value: share.clamp(0.0, 1.0),
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(8),
                          color: color,
                          backgroundColor: const Color(0xffe7eff5))
                    ],
                    if (value != null)
                      Text(
                          living.observed.contains(id)
                              ? (id.startsWith('transit_')
                                  ? (living.row[id + '_date'] ?? '—').toString()
                                  : (living.row['source'] ??
                                          t('Direct price',
                                              'Цена из справочника'))
                                      .toString())
                              : q.direct.contains(id)
                                  ? q.source
                                  : t('Model estimate', 'Модельная оценка'),
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xff526e80)))
                  ]));
        }

        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t('Living costs in ', 'Стоимость жизни · ') + name,
                  style: const TextStyle(
                      fontSize: 21,
                      fontFamily: 'Fredoka',
                      fontWeight: FontWeight.bold,
                      color: Color(0xff145479))),
              Text(
                  t('Bars show the share of income spent. For car purchases, they show how much of the price one month of income covers.',
                      'Полосы показывают долю расходов в доходе. При покупке авто — долю цены, которую покрывает месячный доход.'),
                  style: const TextStyle(color: Color(0xff45637a))),
              if (usesModel)
                Text(
                    t('US benchmarks adjusted for local prices and exchange rates. Car prices use a smaller adjustment.',
                            'Оценки учитывают местные цены и курс. Для покупки авто влияние индекса цен снижено.') +
                        ' World Bank · PA.NUS.PRVT.PLI · ' +
                        (price?.year.toString() ?? '—') +
                        (db?.estimate('PA.NUS.PRVT.PLI', iso) == null
                            ? ''
                            : t(' · regional median', ' · медиана региона')),
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xff45637a))),
              if (code != 'USD' && usesModel)
                Text(rate == null
                    ? (loading
                        ? t('Loading rates…', 'Загрузка курса…')
                        : t('USD conversion unavailable', 'Нет курса к USD'))
                    : 'USD → ' +
                        code +
                        ' · ' +
                        rate.updatedAt.toUtc().toString().split(' ').first +
                        ' UTC · ExchangeRate-API' +
                        (rate.fromCache ? t(' · cached', ' · кэш') : '') +
                        (rate.isStale(DateTime.now())
                            ? t(' · stale', ' · устарел')
                            : '')),
              const SizedBox(height: 12),
              tile(Icons.home_outlined,
                  t('One-bedroom apartment', 'Однокомнатная квартира'), [
                line('rent_center',
                    t('City centre · month', 'В центре · месяц'), q.center),
                line(
                    'rent_outside',
                    t('Outside the centre · month', 'Вне центра · месяц'),
                    q.outside)
              ]),
              tile(Icons.restaurant_outlined, t('Food & Dining', 'Питание'), [
                line(
                    'monthly_groceries',
                    t('Monthly groceries · one person',
                        'Продукты дома · на человека в месяц'),
                    living.groceries),
                const Divider(height: 20),
                Text(t('Casual meal · one person',
                    'Обед в недорогом кафе · на человека')),
                Text(living.meal == null ? missing : money(living.meal!),
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xff123f5a))),
                if (living.meals(income) != null)
                  Text('≈ ' +
                      living.meals(income).toString() +
                      t(' meals out on 10% of income',
                          ' обедов в месяц на 10% дохода')),
                if (living.observed.contains('casual_meal') &&
                    living.row['meal_fx_date'] != null)
                  Text(
                      t('USD conversion · ', 'Пересчёт из USD · ') +
                          living.row['meal_fx_date'].toString(),
                      style: const TextStyle(fontSize: 12)),
                if (living.observed.contains('casual_meal'))
                  Text(
                      [
                        living.row['meal_city'],
                        living.row['meal_date'],
                        living.row['meal_source'] ??
                            living.row['source'] ??
                            t('Direct price', 'Цена из справочника')
                      ].whereType<String>().join(' · '),
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xff526e80)))
                else if (living.meal != null)
                  Text(t('Model estimate', 'Модельная оценка'),
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xff526e80))),
                if (living.row['food_pli'] is num &&
                    living.row['food_year'] != null &&
                    !living.observed
                        .containsAll(['monthly_groceries', 'casual_meal']))
                  Text(
                      t('Food price benchmark · US = 1 · ',
                              'Индекс цен на питание · США = 1 · ') +
                          numText(living.row['food_pli'].toDouble(), 2) +
                          ' · World Bank ICP ' +
                          living.row['food_year'].toString() +
                          (living.row['food_region'] == null
                              ? ''
                              : t(' · regional median ',
                                      ' · медиана региона ') +
                                  living.row['food_region'].toString()),
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xff526e80)))
              ]),
              tile(Icons.directions_transit_rounded,
                  t('Public transport', 'Общественный транспорт'), [
                const SizedBox(height: 8),
                Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                            color: switch (living.network) {
                              'full_network' => const Color(0xffdcf5ed),
                              'informal_only' => const Color(0xffffefce),
                              'no_public_transit' => const Color(0xffffe9df),
                              _ => const Color(0xffeaf4fc)
                            },
                            borderRadius: BorderRadius.circular(12)),
                        child: Text(
                            switch (living.network) {
                              'full_network' => t('Bus and urban rail network',
                                  'Автобусы и городской рельсовый транспорт'),
                              'informal_only' => t(
                                  'Informal / local transit only · estimate',
                                  'Маршрутки или местные автобусы · оценка'),
                              'no_public_transit' => t(
                                  'No regular public transit confirmed in OSM',
                                  'Регулярная сеть не подтверждена в OSM'),
                              'local_network' =>
                                t('Local routes', 'Местные маршруты'),
                              _ => t('Network data unavailable',
                                  'Нет данных о маршрутной сети')
                            },
                            style: const TextStyle(
                                color: Color(0xff14638b),
                                fontWeight: FontWeight.w700)))),
                if (living.row['transit_counts'] is Map)
                  Text(
                      t('Country estimate from mapped routes. Availability varies by town.',
                          'Оценка по маршрутам на карте страны. Уточняйте наличие рейсов в своём городе.'),
                      style: const TextStyle(fontSize: 12)),
                if (living.network == 'local_network' &&
                    living.ticket == null &&
                    living.pass == null)
                  Text(t('Check city fares with the operator.',
                      'Уточните стоимость поездки у городского перевозчика.')),
                if (living.network == 'no_public_transit' &&
                    living.ticket == null &&
                    living.pass == null)
                  Text(t(
                      'Check local services, taxis, boats or car hire before travelling.',
                      'Уточните местные рейсы, доступность такси, лодок и проката авто.')),
                if (living.network == 'informal_only' && living.pass == null)
                  Text(t(
                      'No unified pass verified. Check fares with the operator.',
                      'Единый проездной не подтверждён. Уточните цену у перевозчика.')),
                if (living.row['transit_counts'] is Map)
                  Text(
                      t('OSM route records · ', 'Записи OSM · ') +
                          [
                            for (final mode in [
                              'bus',
                              'tram',
                              'subway',
                              'trolleybus'
                            ])
                              t(
                                      mode,
                                      {
                                        'bus': 'автобус',
                                        'tram': 'трамвай',
                                        'subway': 'метро',
                                        'trolleybus': 'троллейбус'
                                      }[mode]!) +
                                  ' ' +
                                  (living.row['transit_counts'][mode] ?? '—')
                                      .toString()
                          ].join(' · '),
                      style: const TextStyle(fontSize: 12)),
                if (living.row['transit_checked'] != null)
                  Text(
                      '© OpenStreetMap contributors · ODbL · ' +
                          living.row['transit_checked'].toString() +
                          ' · openstreetmap.org/copyright',
                      style: const TextStyle(fontSize: 11)),
                if (living.row['fare_city'] != null)
                  Text(
                      t('City example · local zones and eligibility vary',
                          'Пример для города · зоны и условия могут различаться'),
                      style: const TextStyle(fontSize: 12)),
                if (living.row['fare_city'] != null)
                  Text(
                      living.row['fare_city'].toString() +
                          ' · CostCompass (CC BY 4.0) · https://costcompass.net/data · ' +
                          t('USD conversion ', 'Перевод USD ') +
                          (living.row['fare_fx_date'] ?? '—').toString() +
                          ' · ExchangeRate-API',
                      style: const TextStyle(fontSize: 12)),
                if (living.pass != null || living.network == 'full_network')
                  line('transit_pass_month',
                      t('Monthly pass', 'Проездной на месяц'), living.pass),
                if (living.ticket != null ||
                    living.network == 'full_network' ||
                    living.network == 'informal_only') ...[
                  const SizedBox(height: 10),
                  Text(t('Single ticket', 'Разовая поездка')),
                  Text(living.ticket == null ? missing : money(living.ticket!),
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold)),
                  if (living.ticket != null)
                    Text(
                        living.observed.contains('transit_single_ticket')
                            ? (living.row['transit_single_ticket_date'] ?? '—')
                                .toString()
                            : t('Model estimate', 'Модельная оценка'),
                        style: const TextStyle(fontSize: 12))
                ],
                if (living.observed.contains('transit_pass_month') !=
                        living.observed.contains('transit_single_ticket') &&
                    living.cheaperFrom != null)
                  Text(t('Approximate comparison with one modelled fare.',
                      'Ориентировочное сравнение, один тариф рассчитан по модели.')),
                if (living.cheaperFrom != null)
                  Text(
                      t('Monthly pass is cheaper from ',
                              'Проездной выгоднее от ') +
                          living.cheaperFrom.toString() +
                          t(' rides per month', ' поездок в месяц'),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
              ]),
              tile(Icons.local_gas_station_outlined, t('Petrol', 'Бензин'), [
                line('petrol_l', t('One litre', 'Один литр'), q.fuel),
                if (income != null && q.fuel != null)
                  Text(numText(income / q.fuel!, 1) +
                      t(' L for your entire monthly income',
                          ' л на весь месячный доход'))
              ]),
              tile(Icons.car_rental, t('Car rental', 'Аренда автомобиля'), [
                line('car_rental_day', t('One day', 'Сутки'), q.daily),
                line(
                    'car_rental_month',
                    q.thirtyDays
                        ? t('30 days at the daily rate',
                            '30 суток по суточной ставке')
                        : t('Monthly rate', 'Тариф за месяц'),
                    q.monthly)
              ]),
              carTile(false, q.newCar),
              carTile(true, q.usedCar)
            ]);
      });
}
