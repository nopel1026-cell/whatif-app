// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_data.dart';
import 'comparison_data.dart';

class _Spec {
  final String id,
      en,
      ru,
      unitEn,
      unitRu,
      explanationEn,
      explanationRu,
      source,
      url;
  final bool keepEmpty;
  const _Spec(this.id, this.en, this.ru, this.unitEn, this.unitRu,
      this.explanationEn, this.explanationRu, this.source, this.url,
      {this.keepEmpty = false});
}

/// A single country profile with aligned values for the current and destination countries.
class CountrySummary extends StatelessWidget {
  final AppData data;
  final Country target;
  final Country? origin;
  final bool russian;
  final String Function(Country) name;
  final String Function(Country)? inCountry;
  final bool showTabs;
  final int active;
  final ValueChanged<int>? onSection;
  const CountrySummary(
      {super.key,
      this.active = 0,
      this.showTabs = true,
      this.inCountry,
      this.onSection,
      required this.data,
      required this.target,
      required this.origin,
      required this.russian,
      required this.name});

  static const ink = Color(0xff164e6b);
  static const muted = Color(0xff4c697a);
  static const currentColor = Color(0xff25836f);
  static const targetColor = Color(0xff147eaf);
  static const lineColor = Color(0xffd9e8ef);
  String t(String en, String ru) => russian ? ru : en;
  String number(double value, int decimals) {
    final parts = value.toStringAsFixed(decimals).split('.');
    final whole = parts.first;
    final negative = whole.startsWith('-');
    final digits = negative ? whole.substring(1) : whole;
    var grouped = '';
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) grouped += russian ? ' ' : ',';
      grouped += digits[i];
    }
    return (negative ? '−' : '') +
        grouped +
        (decimals == 0 ? '' : (russian ? ',' : '.') + parts[1]);
  }

  static const undp = 'https://hdr.undp.org/data-center';
  static const wb = 'https://data.worldbank.org/indicator/';
  static const specs = <_Spec>[
    _Spec(
        'human_development_index',
        'Human development · HDI',
        'Человеческое развитие · HDI',
        'Index, 0–1',
        'Индекс, 0–1',
        'HDI combines health, education and income. Its published rank is a country-level measure, not a prediction of your life.',
        'HDI объединяет здоровье, образование и доход. Место в рейтинге описывает страну в целом и не прогнозирует вашу жизнь.',
        'UNDP',
        undp),
    _Spec(
        'life_expectancy_at_birth',
        'Life expectancy',
        'Ожидаемая продолжительность жизни',
        'Years at birth',
        'Лет при рождении',
        'Expected years of life at birth under the mortality rates of the reference year.',
        'Ожидаемое число лет жизни при рождении при сохранении смертности соответствующего года.',
        'UNDP',
        undp),
    _Spec(
        'gdp_per_capita_ppp',
        'GDP per person',
        'ВВП на человека',
        'Current international dollars · PPP',
        'Текущие межд. доллары · ППС',
        'Economic output per person adjusted for purchasing power. It is not a salary.',
        'Объём экономики на человека с поправкой на покупательную способность. Это не зарплата.',
        'World Bank',
        wb + 'NY.GDP.PCAP.PP.CD'),
    _Spec(
        'gnipc',
        'Average income per person',
        'Средний доход на душу населения',
        '2021 international dollars · PPP',
        'Межд. доллары по ППС 2021',
        'Gross national income per person, adjusted for purchasing power. It does not describe a typical household or your salary.',
        'Валовой национальный доход на человека по ППС. Он не равен доходу типичной семьи или вашей зарплате.',
        'UNDP',
        undp),
    _Spec(
        'PA.NUS.PRVT.PLI',
        'Price level',
        'Уровень цен',
        'Household consumption · US = 100',
        'Потребление домохозяйств · США = 100',
        'The national price level of household and nonprofit consumption. Higher values indicate higher prices. This does not estimate rent or a personal budget.',
        'Национальный уровень цен потребления домохозяйств и НКО. Большее значение означает более высокие цены. Индекс не определяет аренду или личный бюджет.',
        'World Bank',
        wb + 'PA.NUS.PRVT.PLI'),
    _Spec(
        'household_consumption_ppp',
        'Consumption per person',
        'Потребление на человека',
        'Current international dollars · PPP',
        'Текущие межд. доллары · ППС',
        'National accounts consumption of households and nonprofits divided by population. This is not personal spending.',
        'Потребление домохозяйств и НКО по национальным счетам на жителя. Это не личные расходы.',
        'World Bank',
        wb + 'NE.CON.PCAP.PP.CD'),
    _Spec(
        'ineq_inc',
        'Income inequality',
        'Неравенство доходов',
        'Atkinson index · %',
        'Индекс Аткинсона · %',
        'Lower values indicate less inequality in income or consumption. Survey years and methods can differ.',
        'Меньшее значение означает меньшее неравенство доходов или потребления. Годы и методы обследований могут различаться.',
        'UNDP',
        undp),
    _Spec(
        'median_equivalised_disposable_income',
        'Median household income',
        'Медианный доход семьи',
        'Local currency · per month',
        'Местная валюта · в месяц',
        'Annual disposable household income adjusted by the square root of household size, shown monthly. Local currencies and survey years differ. Compare your income in the personal assessment.',
        'Располагаемый доход семьи с поправкой на квадратный корень её размера, в пересчёте на месяц. Валюты и годы опросов различаются. Личная оценка доступна отдельно.',
        'OECD IDD',
        'https://www.oecd.org/en/data/datasets/income-and-wealth-distribution-database.html',
        keepEmpty: true),
    _Spec(
        'rent_burden',
        'Rent burden',
        'Доля дохода на аренду',
        'Median share of income · %',
        'Медианная доля дохода · %',
        'Share of income spent on rent by renters. This is not a price for a new lease. The US uses gross income and UK definitions may differ.',
        'Доля дохода арендаторов, уходящая на аренду. Это не цена нового договора. В США используется доход до налогов, в Великобритании есть методические различия.',
        'OECD Housing',
        'https://www.oecd.org/en/data/datasets/oecd-affordable-housing-database.html',
        keepEmpty: true),
    _Spec(
        'VC.IHR.PSRC.P5',
        'Intentional homicides',
        'Умышленные убийства',
        'Victims per 100,000 people',
        'Жертв на 100 000 жителей',
        'Annual victims of intentional homicide. Lower values mean fewer recorded victims. This measures one form of violence and reporting practices vary.',
        'Число жертв умышленных убийств за год. Меньшее значение означает меньше зарегистрированных жертв. Методы учёта различаются.',
        'UNODC / World Bank',
        wb + 'VC.IHR.PSRC.P5'),
    _Spec(
        'temperature',
        'Mean air temperature',
        'Средняя температура воздуха',
        '°C · 1991–2020',
        '°C · 1991–2020',
        'National mean of monthly air temperatures over 1991–2020. The rank runs from warmer to colder. Local conditions vary greatly.',
        'Среднее месячных температур воздуха по стране за 1991–2020 годы. Места идут от более тёплых стран к холодным. Местные условия сильно различаются.',
        'ERA5 / OWID',
        'https://ourworldindata.org/grapher/average-monthly-surface-temperature'),
    _Spec(
        'swimming',
        'Sport participation',
        'Участие в спорте',
        '% of sport participants',
        '% занимавшихся спортом',
        'Canadian sport participants aged 15+ reporting swimming in the previous 12 months. Comparable data for other countries are not included.',
        'Доля занимавшихся спортом канадцев от 15 лет, указавших плавание за 12 месяцев. Сопоставимых данных других стран в выборке нет.',
        'Statistics Canada',
        'https://www150.statcan.gc.ca/n1/daily-quotidien/231010/dq231010b-eng.htm'),
    _Spec(
        'gdp',
        'Total GDP',
        'Общий ВВП',
        'Current US dollars',
        'Текущие доллары США',
        'Total annual economic output in current US dollars. Country size strongly affects this measure.',
        'Годовой объём экономики в текущих долларах США. Размер страны сильно влияет на показатель.',
        'World Bank',
        wb + 'NY.GDP.MKTP.CD'),
    _Spec(
        'population',
        'Population',
        'Население',
        'People',
        'Человек',
        'Total population, including residents regardless of citizenship.',
        'Общая численность населения независимо от гражданства.',
        'World Bank',
        wb + 'SP.POP.TOTL'),
    _Spec(
        'wdi_gni_per_capita',
        'GNI per person · Atlas',
        'ВНД на человека · Atlas',
        'Current US dollars · Atlas method',
        'Текущие доллары США · метод Atlas',
        'Gross national income per person using the World Bank Atlas conversion method. This is not salary.',
        'Валовой национальный доход на человека по методу Atlas Всемирного банка. Это не зарплата.',
        'World Bank',
        wb + 'NY.GNP.PCAP.CD'),
    _Spec(
        'consumption_per_capita',
        'Real consumption per person',
        'Реальное потребление на человека',
        'Constant 2015 US dollars',
        'Доллары США в ценах 2015 года',
        'Household and nonprofit consumption per person in constant 2015 US dollars. This is a national accounts measure.',
        'Потребление домохозяйств и НКО на человека в постоянных долларах 2015 года по национальным счетам.',
        'World Bank',
        wb + 'NE.CON.PRVT.PC.KD'),
    _Spec(
        'NY.GDP.PCAP.CD',
        'GDP per person',
        'ВВП на человека',
        'USD',
        'USD',
        'Annual output per resident in current USD.',
        'Годовой выпуск на жителя в текущих долларах США.',
        'World Bank',
        wb + 'NY.GDP.PCAP.CD'),
    _Spec(
        'EN.ATM.PM25.MC.M3',
        'Air pollution · PM2.5',
        'Загрязнение воздуха · PM2.5',
        'µg/m³',
        'мкг/м³',
        'Population-weighted annual exposure to fine particles.',
        'Годовая концентрация мелких частиц с учётом распределения населения.',
        'World Bank',
        wb + 'EN.ATM.PM25.MC.M3'),
    _Spec(
        'SL.UEM.TOTL.ZS',
        'Unemployment',
        'Безработица',
        '%',
        '%',
        'Share of the labour force unemployed, modelled ILO estimate.',
        'Доля безработных в рабочей силе по модели МОТ.',
        'World Bank',
        wb + 'SL.UEM.TOTL.ZS'),
    _Spec(
        'SE.XPD.TOTL.GD.ZS',
        'Public education spending',
        'Государственные расходы на образование',
        '% GDP',
        '% ВВП',
        'Government education spending as a share of GDP.',
        'Доля государственных расходов на образование в ВВП.',
        'World Bank',
        wb + 'SE.XPD.TOTL.GD.ZS'),
    _Spec(
        'SH.XPD.CHEX.PC.CD',
        'Health spending per person',
        'Расходы на медицину на человека',
        'USD',
        'USD',
        'Annual current health expenditure per resident, including public and private spending.',
        'Текущие расходы на здравоохранение за год на жителя из всех источников.',
        'World Bank',
        wb + 'SH.XPD.CHEX.PC.CD'),
  ];

  String format(_Spec spec, double value, Country c) {
    switch (spec.id) {
      case 'NY.GDP.PCAP.CD':
      case 'SH.XPD.CHEX.PC.CD':
        return number(value, 2) + ' USD';
      case 'SL.UEM.TOTL.ZS':
      case 'SE.XPD.TOTL.GD.ZS':
        return number(value, 2) + '%';
      case 'EN.ATM.PM25.MC.M3':
        return number(value, 2);

      case 'human_development_index':
        return number(value, 3);
      case 'life_expectancy_at_birth':
        return number(value, 1) + ' ' + t('years', 'лет');
      case 'gdp_per_capita_ppp':
      case 'gnipc':
      case 'household_consumption_ppp':
        return number(value, 0) + ' ' + t('int. dollars', 'межд. долл.');
      case 'PA.NUS.PRVT.PLI':
        return number(value, 1);
      case 'ineq_inc':
      case 'rent_burden':
        return number(value, 1) + '%';
      case 'median_equivalised_disposable_income':
        return number(value / 12, 0) + ' ' + c.currency;
      case 'VC.IHR.PSRC.P5':
        return number(value, 2);
      case 'temperature':
        return number(value, 1) + ' °C';
      case 'gdp':
        return value >= 1e12
            ? number(value / 1e12, 2) + ' ' + t('trillion USD', 'трлн USD')
            : number(value / 1e9, 2) + ' ' + t('billion USD', 'млрд USD');
      case 'population':
        return number(value, 0);
      case 'wdi_gni_per_capita':
      case 'consumption_per_capita':
        return number(value, 0) + ' USD';
      case 'swimming':
        return t('Swimming', 'Плавание') + ' · ' + number(value, 0) + '%';
      default:
        return number(value, 1);
    }
  }

  void showDetails(BuildContext context, _Spec spec) {
    showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: const Color(0xfff3faff),
        builder: (context) => SafeArea(
            child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
                child: SingleChildScrollView(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                      Text(russian ? spec.ru : spec.en,
                          style: const TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w700,
                              color: ink)),
                      const SizedBox(height: 10),
                      Text(russian ? spec.explanationRu : spec.explanationEn,
                          style: const TextStyle(
                              fontSize: 16, height: 1.45, color: muted)),
                      const SizedBox(height: 12),
                      Text(
                          t('Ranks use the same year and economies with available data. Ties share a rank. Direction is explained by each measure.',
                              'Места рассчитаны для одного года среди экономик с данными. При равных значениях место одинаковое. Направление зависит от показателя.'),
                          style: const TextStyle(
                              fontSize: 14, height: 1.4, color: muted)),
                      if (spec.id == 'human_development_index')
                        Text(
                            t('HDI rank is the official UNDP rank.',
                                'Место HDI опубликовано ПРООН.'),
                            style: const TextStyle(color: muted)),
                      if ([
                            'NY.GDP.PCAP.CD',
                            'SH.XPD.CHEX.PC.CD',
                            'SE.XPD.TOTL.GD.ZS'
                          ].contains(spec.id) ||
                          spec.id == 'PA.NUS.PRVT.PLI' ||
                          spec.id == 'gnipc' ||
                          spec.id == 'gdp_per_capita_ppp' ||
                          spec.id == 'household_consumption_ppp' ||
                          spec.id == 'gdp' ||
                          spec.id == 'population' ||
                          spec.id == 'wdi_gni_per_capita' ||
                          spec.id == 'consumption_per_capita' ||
                          spec.id == 'human_development_index' ||
                          spec.id == 'life_expectancy_at_birth')
                        Text(
                            t('Higher values are ranked first.',
                                'Большие значения идут первыми.'),
                            style: const TextStyle(color: muted)),
                      if (['EN.ATM.PM25.MC.M3', 'SL.UEM.TOTL.ZS']
                              .contains(spec.id) ||
                          spec.id == 'VC.IHR.PSRC.P5' ||
                          spec.id == 'ineq_inc')
                        Text(
                            t('Lower values are ranked first.',
                                'Меньшие значения идут первыми.'),
                            style: const TextStyle(color: muted)),
                      TextButton.icon(
                          onPressed: () => launchUrl(Uri.parse(spec.url)),
                          icon: const Icon(Icons.open_in_new, size: 17),
                          label: Text(spec.source)),
                      TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(t('Close', 'Закрыть'))),
                    ])))));
  }

  @override
  Widget build(BuildContext context) {
    final current = origin?.iso3 == target.iso3 ? null : origin;
    final comparison = data.comparisons;
    final countries = [if (current != null) current, target];
    final price = current == null
        ? null
        : comparison?.common('PA.NUS.PRVT.PLI', current.iso3, target.iso3);
    final life = current == null
        ? null
        : comparison?.common(
            'life_expectancy_at_birth', current.iso3, target.iso3);

    String? insight, lifeInsight;
    if (current != null) {
      final place = inCountry ?? name;
      final where = t(' in ', ' в ') + place(target);
      final versus = t(' compared with ', ' по сравнению с показателем в ');
      final reference = t(name(current), place(current));
      if (price != null && price.first > 0) {
        final delta = (price.second / price.first - 1) * 100;
        final amount = number(delta.abs(), 1) + '%';
        final diff = delta.abs() < 0.05
            ? t(' are similar', ' почти одинаковы')
            : t(' are ' + amount + (delta > 0 ? ' higher' : ' lower'),
                (delta > 0 ? ' выше на ' : ' ниже на ') + amount);
        insight = t('Consumer prices', 'Потребительские цены') +
            where +
            diff +
            versus +
            reference +
            ' (' +
            price.year.toString() +
            ').';
      }
      if (life != null) {
        final delta = life.second - life.first;
        final years = number(delta.abs(), 1);
        final diff = delta.abs() < 0.05
            ? t(' is similar', ' почти одинакова')
            : t(' is ' + years + ' years ' + (delta > 0 ? 'longer' : 'shorter'),
                (delta > 0 ? ' выше на ' : ' ниже на ') + years + ' г.');
        lifeInsight =
            t('Life expectancy', 'Ожидаемая продолжительность жизни') +
                where +
                diff +
                versus +
                reference +
                ' (' +
                life.year.toString() +
                ').';
      }
    }
    Widget panel(Country c, Widget child) => Expanded(
        child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 9),
            decoration: BoxDecoration(
                color: c.iso3 == target.iso3
                    ? const Color(0xffe1f3ff)
                    : const Color(0xffdef5eb),
                borderRadius: BorderRadius.circular(10)),
            child: child));
    Widget fact(String id, String en, String ru, Country c) {
      final pair = current == null
          ? null
          : comparison?.common(id, current.iso3, target.iso3);
      final p = pair == null
          ? comparison?.display(id, c.iso3)
          : ComparisonPoint(
              pair.year, c.iso3 == target.iso3 ? pair.second : pair.first);
      final rank = p == null ? null : comparison?.rank(id, c.iso3, p.year);
      final v = p?.value ?? 0;
      final value = id == 'gdp_per_capita_ppp'
          ? number(v, 0)
          : v >= 1e12
              ? number(v / 1e12, 2) + t(' trillion', ' трлн')
              : v >= 1e9
                  ? number(v / 1e9, 2) + t(' billion', ' млрд')
                  : v >= 1e6
                      ? number(v / 1e6, 1) + t(' million', ' млн')
                      : number(v, 0);
      return Padding(
          padding: const EdgeInsets.only(top: 10),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t(en, ru),
                style: const TextStyle(
                    fontSize: 10, fontWeight: FontWeight.w800, color: muted)),
            Text(
                p == null
                    ? t('Unavailable', 'Нет данных')
                    : (id == 'population' ? '' : r'$') + value,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.bold, color: ink)),
            if (rank != null)
              Text(
                  t('Rank #', 'Место #') +
                      rank.rank.toString() +
                      ' / ' +
                      rank.count.toString(),
                  style: TextStyle(
                      color: c.iso3 == target.iso3 ? targetColor : currentColor,
                      fontSize: 12,
                      fontWeight: FontWeight.bold)),
            if (p != null)
              Text(
                  (comparison?.estimate(id, c.iso3) == null
                          ? ''
                          : t('Estimate · ', 'Оценка · ')) +
                      p.year.toString(),
                  style: const TextStyle(fontSize: 11, color: muted))
          ]));
    }

    Widget countryHeader(Country c, bool destination) {
      final color = destination ? targetColor : currentColor;
      return panel(
          c,
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                destination
                    ? t('DESTINATION', 'НАЗНАЧЕНИЕ')
                    : t('CURRENT', 'ТЕКУЩАЯ'),
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                    color: color)),
            const SizedBox(height: 3),
            Text(name(c),
                style: const TextStyle(
                    fontSize: 17, color: ink, fontWeight: FontWeight.w700)),
            if (active == 0) fact('gdp', 'GDP · USD', 'ВВП · USD', c),
            if (active == 0)
              fact('gdp_per_capita_ppp', 'GDP PER CAPITA · PPP',
                  'ВВП НА ЧЕЛ. · ППС', c),
            if (active == 0) fact('population', 'POPULATION', 'НАСЕЛЕНИЕ', c),
            if (c.iso3 == 'GBR')
              Text(t('United Kingdom data', 'Данные Великобритании'),
                  style: const TextStyle(fontSize: 11, color: muted)),
          ]));
    }

    Widget row(_Spec spec) {
      final shared = current == null
          ? null
          : comparison?.common(spec.id, current.iso3, target.iso3);
      final points = <ComparisonPoint?>[];
      for (final c in countries) {
        final point = shared == null
            ? comparison?.display(spec.id, c.iso3)
            : ComparisonPoint(shared.year,
                c.iso3 == current!.iso3 ? shared.first : shared.second);
        final fallback = data.find(c.iso3, spec.id);
        points.add(point ??
            (fallback == null
                ? null
                : ComparisonPoint(fallback.year, fallback.value)));
      }
      if (points.every((p) => p == null)) return const SizedBox.shrink();
      final comparable = shared != null &&
          points.every((p) => p != null && p.value >= 0) &&
          !['median_equivalised_disposable_income', 'rent_burden']
              .contains(spec.id);
      final maxValue = comparable
          ? points.map((p) => p!.value).reduce((a, b) => a > b ? a : b)
          : 0.0;
      Widget cell(int i) {
        final point = points[i];
        final c = countries[i];
        final color = c.iso3 == target.iso3 ? targetColor : currentColor;
        final rank = point == null
            ? null
            : comparison?.rank(spec.id, c.iso3, point.year);
        return panel(
            c,
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  point == null
                      ? t('Unavailable', 'Нет данных')
                      : format(spec, point.value, c),
                  style: TextStyle(
                      fontSize: spec.id == 'human_development_index' ? 25 : 17,
                      fontWeight: FontWeight.w700,
                      color: point == null ? muted : ink,
                      height: 1.2)),
              if (comparable && maxValue > 0) ...[
                const SizedBox(height: 7),
                ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                        value: point!.value / maxValue,
                        minHeight: 5,
                        color: color,
                        backgroundColor: const Color(0xffe4eef2))),
              ],
              if (point != null &&
                  comparison?.estimate(spec.id, c.iso3) != null)
                Text(
                    t('Estimate · regional median',
                            'Оценка · медиана региона') +
                        ' · ' +
                        comparison!
                            .estimate(spec.id, c.iso3)!['region']
                            .toString(),
                    style: const TextStyle(fontSize: 12, color: muted)),
              if (rank != null) ...[
                const SizedBox(height: 5),
                Text(
                    t('Rank ', 'Место ') +
                        '#' +
                        rank.rank.toString() +
                        ' / ' +
                        rank.count.toString(),
                    style: TextStyle(
                        fontSize: 12,
                        color: color,
                        fontWeight: FontWeight.w700)),
              ],
              if (point != null)
                Text(
                    spec.id == 'temperature'
                        ? '1991–2020'
                        : point.year.toString(),
                    style: const TextStyle(fontSize: 12, color: muted)),
            ]));
      }

      return InkWell(
          key: ValueKey(spec.id),
          onTap: () => showDetails(context, spec),
          child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      Expanded(
                          child: Text(russian ? spec.ru : spec.en,
                              style: const TextStyle(
                                  color: ink,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15))),
                      const Icon(Icons.info_outline, size: 17, color: muted),
                    ]),
                    Text(russian ? spec.unitRu : spec.unitEn,
                        style: const TextStyle(color: muted, fontSize: 12)),
                    const SizedBox(height: 8),
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (countries.length == 2) ...[
                            cell(0),
                            const SizedBox(width: 14),
                            cell(1)
                          ] else
                            cell(0),
                        ]),
                    if (points.length == 2 &&
                        points[0] != null &&
                        points[1] != null &&
                        points[0]!.year != points[1]!.year)
                      Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                              t('Different reporting years',
                                  'Разные годы наблюдений'),
                              style:
                                  const TextStyle(fontSize: 12, color: muted))),
                    const SizedBox(height: 5),
                    Text(spec.source,
                        style: const TextStyle(fontSize: 11, color: muted)),
                  ])));
    }

    return Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: lineColor)),
        clipBehavior: Clip.antiAlias,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                  gradient: LinearGradient(
                      colors: [Color(0xffe1f3ff), Color(0xfff1fafb)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (active == 0)
                      const Icon(Icons.public_rounded,
                          color: targetColor, size: 24),
                    const SizedBox(height: 4),
                    Text(
                        current == null
                            ? t('Country overview', 'Общие показатели страны')
                            : t('Country comparison', 'Общие показатели стран'),
                        style: const TextStyle(
                            fontFamily: 'Fredoka',
                            fontSize: 25,
                            fontWeight: FontWeight.w700,
                            color: ink)),
                    const SizedBox(height: 12),
                    const Divider(color: lineColor, height: 20),
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (current != null) ...[
                            countryHeader(current, false),
                            const SizedBox(width: 14)
                          ],
                          countryHeader(target, true),
                        ]),
                    if (active == 0 && insight != null) ...[
                      const SizedBox(height: 12),
                      Text(insight,
                          style: const TextStyle(
                              fontSize: 14, height: 1.35, color: ink)),
                    ],
                    if (active == 0 && lifeInsight != null) ...[
                      const SizedBox(height: 5),
                      Text(lifeInsight,
                          style: const TextStyle(
                              fontSize: 14, height: 1.35, color: ink)),
                    ],
                  ])),
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (showTabs)
                      SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(children: [
                            for (final item in [
                              t('Development', 'Развитие'),
                              t('Economy and costs', 'Экономика и расходы'),
                              t('Safety and climate', 'Безопасность и климат'),
                              t('Your options', 'Ваши возможности')
                            ].asMap().entries)
                              Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                      label: Text(item.value),
                                      selected: active == item.key,
                                      showCheckmark: false,
                                      onSelected: (_) =>
                                          onSection?.call(item.key)))
                          ])),
                    for (final i in const [
                      [0, 1, 19, 20],
                      [3, 4, 5, 6, 7, 8, 14, 15, 16, 18],
                      [9, 10, 11, 17],
                      <int>[]
                    ][active]) ...[
                      row(specs[i]),
                      const Divider(height: 1, color: lineColor)
                    ],
                    if (active != 3)
                      Text(
                          t('Ranks compare available economies. Tap an indicator for its meaning and source.',
                              'Места среди экономик с данными. Нажмите на показатель, чтобы узнать методику и источник.'),
                          style: const TextStyle(
                              color: muted, fontSize: 12, height: 1.4)),
                  ])),
        ]));
  }
}
