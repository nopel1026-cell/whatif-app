// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'expense_model.dart';
import 'financial_models.dart';
import 'comparison_data.dart';

class DestinationExpenses extends StatefulWidget {
  final String iso, code, name;
  final bool russian, net, loading;
  final double? income;
  final String housing;
  final ComparisonData? db;
  final CurrencyRates? rates;
  final Future<(PriceBook, PriceBook)> books;
  const DestinationExpenses(
      {super.key,
      required this.iso,
      required this.code,
      required this.name,
      required this.russian,
      required this.net,
      required this.loading,
      required this.income,
      required this.housing,
      required this.db,
      required this.rates,
      required this.books});
  @override
  State<DestinationExpenses> createState() => _DestinationExpensesState();
}

class _DestinationExpensesState extends State<DestinationExpenses> {
  bool central = false;
  String other = '';
  String t(String en, String ru) => widget.russian ? ru : en;
  String numText(double x, [int precision = 2]) {
    final parts = x.toStringAsFixed(precision).split('.');
    return parts.first.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),
            (_) => widget.russian ? ' ' : ',') +
        (parts.length == 1 ? '' : (widget.russian ? ',' : '.') + parts.last);
  }

  String money(double x) => numText(x) + ' ' + widget.code;
  @override
  Widget build(BuildContext context) => FutureBuilder<(PriceBook, PriceBook)>(
      future: widget.books,
      builder: (_, snap) {
        if (snap.hasError)
          return Text(
              t('Price guide unavailable', 'Справочник цен недоступен'));
        if (!snap.hasData) return const LinearProgressIndicator();
        final books = snap.data!;
        final q = books.$1
            .quote(widget.iso, widget.code, widget.db, widget.rates, books.$2);
        final income = widget.income;
        final renting = widget.housing == 'rent';
        final rent = renting ? (central ? q.center : q.outside) : 0.0;
        final costs = double.tryParse(other.trim().replaceAll(',', '.'));
        final valid = costs != null && costs.isFinite && costs >= 0;
        final canSave = widget.net && income != null && rent != null && valid;
        final months = canSave ? q.months(income, rent, costs) : null;
        final price = widget.db?.display('PA.NUS.PRVT.PLI', widget.iso);
        final rate = widget.rates;
        final usesModel = q.direct.length < 6;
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
                          q.direct.contains(id)
                              ? q.source
                              : t('Model estimate', 'Модельная оценка'),
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xff526e80)))
                  ]));
        }

        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t('Monthly costs in ', 'Расходы за месяц · ') + widget.name,
                  style: const TextStyle(
                      fontSize: 21,
                      fontFamily: 'Fredoka',
                      fontWeight: FontWeight.bold,
                      color: Color(0xff145479))),
              Text(
                  t('Each bar shows the share of one month’s income. Options are priced separately.',
                      'Полосы показывают долю месячного дохода. Варианты рассчитаны отдельно.'),
                  style: const TextStyle(color: Color(0xff45637a))),
              if (usesModel)
                Text(
                    t('US baseline × consumer price index / 100 × exchange rate. Local offers can differ.',
                            'База США × индекс потребительских цен / 100 × курс. Местные предложения могут отличаться.') +
                        ' World Bank · PA.NUS.PRVT.PLI · ' +
                        (price?.year.toString() ?? '—') +
                        (widget.db?.estimate('PA.NUS.PRVT.PLI', widget.iso) ==
                                null
                            ? ''
                            : t(' · regional median', ' · медиана региона')),
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xff45637a))),
              if (widget.code != 'USD' && usesModel)
                Text(rate == null
                    ? (widget.loading
                        ? t('Loading rates…', 'Загрузка курса…')
                        : t('USD conversion unavailable', 'Нет курса к USD'))
                    : 'USD → ' +
                        widget.code +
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
              tile(Icons.directions_car_outlined,
                  t('New compact car', 'Новый компактный автомобиль'), [
                line('compact_car_buy',
                    t('Toyota Corolla class', 'Класс Toyota Corolla'), q.car),
                if (!widget.net)
                  Text(t('Select after-tax income to calculate savings.',
                      'Для расчёта накоплений укажите доход после налогов.'))
                else if (income != null && q.car != null) ...[
                  const Divider(height: 24),
                  if (renting)
                    Wrap(spacing: 6, children: [
                      for (final v in [false, true])
                        ChoiceChip(
                            label: Text(v
                                ? t('Centre', 'Центр')
                                : t('Outside centre', 'Вне центра')),
                            selected: central,
                            onSelected: (_) => setState(() => central = v))
                    ])
                  else
                    Text(t('Housing excluded from this calculation.',
                        'Жильё исключено из расчёта.')),
                  const SizedBox(height: 10),
                  TextField(
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (v) => setState(() => other = v),
                      decoration: InputDecoration(
                          labelText: t('Other monthly expenses',
                              'Прочие расходы в месяц'),
                          suffixText: widget.code,
                          hintText: '0',
                          errorText: other.isNotEmpty && !valid
                              ? t('Enter zero or more', 'Введите число от нуля')
                              : null)),
                  const SizedBox(height: 8),
                  Text(t(
                      'Include all regular spending except the rent selected above. Enter 0 if none.',
                      'Учтите все регулярные траты, кроме выбранной выше аренды. Если трат нет, введите 0.')),
                  if (canSave) ...[
                    Text(
                        t('Monthly balance · ', 'Остаток за месяц · ') +
                            money(income - rent - costs),
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text(
                        months == null
                            ? t('No money left for savings',
                                'Нет свободных средств для накоплений')
                            : months.toString() +
                                t(' months if you save the entire balance',
                                    ' мес., если откладывать весь остаток'),
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xff10628b)))
                  ]
                ]
              ])
            ]);
      });
}
