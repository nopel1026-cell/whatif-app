import 'expense_model.dart';
import 'destination_expenses.dart';
import 'country_cloud.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'app_data.dart';
import 'calculation.dart';
import 'currency_rates.dart';
import 'financial_models.dart';
import 'scenario_card.dart';
import 'country_summary.dart';
import 'strings.dart';

void main() => runApp(const WhatIfApp());

class WhatIfApp extends StatefulWidget {
  final AppData? initialData;
  final CurrencyRateService? rateService;
  const WhatIfApp({super.key, this.initialData, this.rateService});
  @override
  State<WhatIfApp> createState() => _WhatIfAppState();
}

class _WhatIfAppState extends State<WhatIfApp> {
  bool russian = false;
  late final CurrencyRateService rateService =
      widget.rateService ?? CurrencyRateService();
  @override
  void dispose() {
    if (widget.rateService == null) rateService.client.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: Copy(russian).get('title'),
        locale: Locale(russian ? 'ru' : 'en'),
        supportedLocales: const [Locale('en'), Locale('ru')],
        // ignore: deprecated_member_use
        localizationsDelegates: const [
          // ignore: deprecated_member_use
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          // ignore: deprecated_member_use
          GlobalCupertinoLocalizations.delegate
        ],
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
            useMaterial3: true,
            colorScheme:
                ColorScheme.fromSeed(seedColor: const Color(0xff1688d2)),
            scaffoldBackgroundColor: const Color(0xffdff3ff),
            inputDecorationTheme: InputDecorationTheme(
                filled: true,
                fillColor: Colors.white,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: Color(0xffb9dff3))))),
        home: Home(
            initialData: widget.initialData,
            rateService: rateService,
            russian: russian,
            onLanguageChanged: (value) => setState(() => russian = value)),
      );
}

class Home extends StatefulWidget {
  final AppData? initialData;
  final CurrencyRateService rateService;
  final bool russian;
  final ValueChanged<bool> onLanguageChanged;
  const Home(
      {super.key,
      this.initialData,
      required this.rateService,
      required this.russian,
      required this.onLanguageChanged});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final formKey = GlobalKey<FormState>();
  final age = TextEditingController(), income = TextEditingController();
  final adults = TextEditingController(text: '1'),
      children = TextEditingController(text: '0');
  late final Future<AppData> dataFuture = widget.initialData == null
      ? AppData.load()
      : Future.value(widget.initialData!);
  String? currentCountry, destinationCountry;
  String currency = '', gender = 'notSpecified', housing = 'rent';
  bool yearly = false, afterTax = true, assessCurrent = false;
  bool currencyManuallyChosen = false;
  bool householdIncome = false;
  bool ageTooYoung = false;
  Future<CurrencyRates?>? ratesFuture;
  int page = 0, returnPage = 0, formStep = 0;
  Future<(PriceBook, PriceBook)>? priceRequest;
  Future<(PriceBook, PriceBook)> priceBooks(PriceBook local) async {
    if (!PriceBook.configured)
      return (local, local);
    return (await PriceBook.load(), local);
  }

  bool expenseFxRequested = false;
  String targetCodeForPrices = "";
  int activeSection = 0;
  final resultsScroll = ScrollController();
  final sectionAnchor = GlobalKey();

  void selectSection(int index) {
    setState(() {
      if (index == 3 &&
          currency != 'USD' &&
          currency == targetCodeForPrices &&
          !expenseFxRequested) {
        ratesFuture = widget.rateService.load();
        expenseFxRequested = true;
      }
      activeSection = index;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final anchor = sectionAnchor.currentContext;
      if (index == 0 && resultsScroll.hasClients) {
        resultsScroll.jumpTo(0);
        return;
      }
      if (anchor != null && resultsScroll.hasClients) {
        Scrollable.ensureVisible(anchor,
            duration: MediaQuery.disableAnimationsOf(anchor)
                ? Duration.zero
                : const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic);
      }
    });
  }

  Widget resultNavigation() {
    final labels = [
      tr('Development', 'Развитие'),
      tr('Economy and costs', 'Экономика и расходы'),
      tr('Safety and climate', 'Безопасность и климат'),
      tr('Your options', 'Ваши возможности')
    ];
    const icons = [
      Icons.insights_rounded,
      Icons.account_balance_wallet_outlined,
      Icons.shield_outlined,
      Icons.person_outline_rounded
    ];
    return Material(
        color: Colors.white,
        elevation: 8,
        child: SafeArea(
            top: false,
            child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 700),
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final entry in labels.asMap().entries)
                            Expanded(
                                child: Semantics(
                                    selected: entry.key == activeSection,
                                    button: true,
                                    child: InkWell(
                                        onTap: () => selectSection(entry.key),
                                        child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 7, horizontal: 2),
                                            child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  AnimatedContainer(
                                                      duration: const Duration(
                                                          milliseconds: 180),
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 15,
                                                          vertical: 4),
                                                      decoration: BoxDecoration(
                                                          color: entry.key ==
                                                                  activeSection
                                                              ? const Color(
                                                                  0xffd7efff)
                                                              : Colors
                                                                  .transparent,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(
                                                                      24)),
                                                      child: Icon(
                                                          icons[entry.key],
                                                          size: 22,
                                                          color: entry.key ==
                                                                  activeSection
                                                              ? const Color(
                                                                  0xff076baf)
                                                              : const Color(
                                                                  0xff526e80))),
                                                  const SizedBox(height: 3),
                                                  Text(entry.value,
                                                      textAlign:
                                                          TextAlign.center,
                                                      style: TextStyle(
                                                          fontSize: 11,
                                                          height: 1.15,
                                                          fontWeight: entry
                                                                      .key ==
                                                                  activeSection
                                                              ? FontWeight.w800
                                                              : FontWeight.w500,
                                                          color: entry.key ==
                                                                  activeSection
                                                              ? const Color(
                                                                  0xff075987)
                                                              : const Color(
                                                                  0xff526e80)))
                                                ])))))
                        ])))));
  }

  bool showDestinationError = false;
  bool showCurrencyError = false;
  bool scenarioHintDismissed = false;
  static const scenarioHintKey = 'whatif_scenario_flip_learned_v1';
  String t(String key) => Copy(widget.russian).get(key);
  String tr(String english, String russian) =>
      widget.russian ? russian : english;

  @override
  void initState() {
    super.initState();
    loadScenarioHint();
    age.addListener(() {
      final value = int.tryParse(age.text.trim());
      final next = value != null && value < 18;
      if (next != ageTooYoung && mounted) setState(() => ageTooYoung = next);
    });
  }

  Future<void> loadScenarioHint() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted &&
          (prefs.getBool(scenarioHintKey) ?? false) &&
          !scenarioHintDismissed) setState(() => scenarioHintDismissed = true);
    } catch (_) {/* The feature also works without persistent storage. */}
  }

  Future<void> markScenarioHintLearned() async {
    if (!scenarioHintDismissed) setState(() => scenarioHintDismissed = true);
    try {
      await (await SharedPreferences.getInstance())
          .setBool(scenarioHintKey, true);
    } catch (_) {/* Keep the setting for this session. */}
  }

  static const englishCountries = {
    'RUS': 'Russia',
    'USA': 'United States',
    'GBR': 'England',
    'URY': 'Uruguay',
    'ZAF': 'South Africa',
    'POL': 'Poland',
    'NZL': 'New Zealand',
    'CAN': 'Canada',
    'CHN': 'China',
    'MNG': 'Mongolia',
    'AUS': 'Australia'
  };
  static const russianForms = {
    'RUS': 'России',
    'USA': 'США',
    'GBR': 'Англии',
    'URY': 'Уругвае',
    'ZAF': 'ЮАР',
    'POL': 'Польше',
    'NZL': 'Новой Зеландии',
    'CAN': 'Канаде',
    'CHN': 'Китае',
    'MNG': 'Монголии',
    'AUS': 'Австралии'
  };
  static const countryBackgrounds = {
    'RUS': 'assets/russia_scenario.png',
    'USA': 'assets/usa_scenario.png',
    'GBR': 'assets/england_scenario.png',
    'URY': 'assets/uruguay_scenario.png',
    'ZAF': 'assets/south_africa_scenario.png',
    'POL': 'assets/poland_scenario.png',
    'NZL': 'assets/new_zealand_scenario.png',
    'CAN': 'assets/canada_scenario.png',
    'CHN': 'assets/china_scenario.png',
    'MNG': 'assets/mongolia_scenario.png',
  };
  String countryName(Country c) => widget.russian
      ? c.name
      : (englishCountries[c.iso3] ?? (c.english.isEmpty ? c.name : c.english));
  String countryIn(Country c) => widget.russian
      ? (russianForms[c.iso3] ?? 'стране «' + c.name + '»')
      : (c.iso3 == 'USA' ? 'the United States' : countryName(c));
  String formatNumber(double value, {int decimals = 2}) => widget.russian
      ? value.toStringAsFixed(decimals).replaceAll('.', ',')
      : value.toStringAsFixed(decimals);
  @override
  void dispose() {
    resultsScroll.dispose();
    age.dispose();
    income.dispose();
    adults.dispose();
    children.dispose();
    super.dispose();
  }

  String? validateInteger(String? text, int min, int max) {
    final value = int.tryParse((text ?? '').trim());
    return value == null || value < min || value > max
        ? tr('Enter a whole number from $min to $max',
            'Введите целое число от $min до $max')
        : null;
  }

  String? validateIncome(String? text) {
    final value = double.tryParse((text ?? '').trim().replaceAll(',', '.'));
    return value == null || !value.isFinite || value <= 0
        ? t('incomeError')
        : null;
  }

  String? validateAge(String? text) {
    final value = int.tryParse((text ?? '').trim());
    if (value == null || value < 18)
      return tr('You must be 18 or older to use the app.',
          'Приложение доступно только пользователям от 18 лет.');
    return value > 130
        ? tr('Please enter a valid age.', 'Введите корректный возраст.')
        : null;
  }

  void showResult(AppData data) {
    final valid = formKey.currentState?.validate() ?? false;
    setState(() => showDestinationError = destinationCountry == null);
    if (valid && destinationCountry != null) {
      final needsTarget =
          currency != data.country(destinationCountry!).currency;
      final needsCurrent = assessCurrent &&
          currentCountry != null &&
          currency != data.country(currentCountry!).currency;
      setState(() {
        targetCodeForPrices = data.country(destinationCountry!).currency;
        expenseFxRequested = needsTarget || needsCurrent;
        ratesFuture = needsTarget || needsCurrent
            ? widget.rateService.load()
            : Future.value(null);
        page = 2;
      });
    }
  }

  void nextStep() {
    final valid = formKey.currentState?.validate() ?? false;
    if (formStep == 1 && currency.isEmpty) {
      setState(() => showCurrencyError = true);
      return;
    }
    if (formStep == 0)
      setState(() => showDestinationError = destinationCountry == null);
    if (valid && (formStep != 0 || destinationCountry != null))
      setState(() => formStep++);
  }

  void showAbout() => setState(() {
        returnPage = page;
        page = 3;
      });

  Widget textField(String label, TextEditingController controller,
          String? Function(String?) validator, {bool decimal = false}) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: TextFormField(
              controller: controller,
              validator: validator,
              keyboardType: TextInputType.numberWithOptions(decimal: decimal),
              decoration: InputDecoration(labelText: label)));
  Widget choice(String label, bool selected, VoidCallback onSelected) =>
      ChoiceChip(
          label: Text(label),
          selected: selected,
          onSelected: (_) => setState(onSelected),
          showCheckmark: true,
          selectedColor: const Color(0xffc7eaff),
          backgroundColor: Colors.white,
          side: BorderSide(
              color:
                  selected ? const Color(0xff278ed0) : const Color(0xffcce5f3)),
          labelStyle: TextStyle(
              color:
                  selected ? const Color(0xff075c91) : const Color(0xff365c73),
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8));
  Widget choiceGroup(String title, List<Widget> choices,
          {String? description}) =>
      Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: const TextStyle(
                    fontFamily: 'Fredoka',
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Color(0xff215f82))),
            if (description != null) ...[
              const SizedBox(height: 4),
              Text(description,
                  style: const TextStyle(color: Color(0xff526e80), height: 1.4))
            ],
            const SizedBox(height: 9),
            Wrap(spacing: 8, runSpacing: 8, children: choices)
          ]));
  Widget card(String title, String text, IconData icon, {String? source}) =>
      Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xffe0edf5))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: const Color(0xffe9f4fb),
                    borderRadius: BorderRadius.circular(14)),
                child: Icon(icon, color: const Color(0xff3e7da8), size: 22)),
            const SizedBox(width: 14),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 9),
                  SelectableText(text,
                      style: const TextStyle(fontSize: 15, height: 1.5)),
                  if (source != null) ...[
                    const SizedBox(height: 12),
                    SelectableText(source,
                        style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xff5b7183),
                            height: 1.4))
                  ]
                ]))
          ]));

  Widget priceCard(Country target, Country? origin, Indicator? targetData,
      Indicator? originData, String uk) {
    final targetLevel = targetData == null
        ? null
        : PriceLevel(target.iso3, targetData.value, targetData.year);
    final originLevel = originData == null || origin == null
        ? null
        : PriceLevel(origin.iso3, originData.value, originData.year);
    final ratio = targetLevel == null || originLevel == null
        ? null
        : targetLevel.relativeTo(originLevel);
    final sameYear = ratio != null;
    final base = [
      100.0,
      if (targetLevel != null) targetLevel.value,
      if (sameYear) originLevel!.value
    ].reduce((a, b) => a > b ? a : b);
    Widget bar(String label, PriceLevel level, Color color) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(label,
                    style: const TextStyle(fontWeight: FontWeight.w600))),
            Text(formatNumber(level.value, decimals: 1))
          ]),
          const SizedBox(height: 6),
          Semantics(
              label:
                  '$label: ${formatNumber(level.value, decimals: 1)}, USA 100',
              child: LinearProgressIndicator(
                  value: (level.value / base).clamp(0.0, 1.0),
                  minHeight: 10,
                  borderRadius: BorderRadius.circular(8),
                  backgroundColor: const Color(0xffe5f1f7),
                  color: color)),
        ]));
    String message;
    if (targetLevel == null) {
      message = tr('Price data for this country is not available.',
          'Данные об уровне цен для этой страны недоступны.');
    } else if (origin == null) {
      message = tr(
          'In ${targetLevel.year}, the national consumer price level index was ${formatNumber(targetLevel.value, decimals: 1)} (United States = 100).',
          'В ${targetLevel.year} году индекс уровня цен национальной потребительской корзины составлял ${formatNumber(targetLevel.value, decimals: 1)} (США = 100).');
    } else if (ratio == null) {
      message = tr(
          'Comparable price data for both countries in the same year is not available.',
          'Сопоставимых данных об уровне цен за один год для обеих стран нет.');
    } else {
      final direction = ratio > 100.05
          ? tr('${countryName(target)} looks more expensive on this measure.',
              'По этому показателю ${countryName(target)} выглядит дороже.')
          : ratio < 99.95
              ? tr(
                  '${countryName(origin)} looks more expensive on this measure.',
                  'По этому показателю ${countryName(origin)} выглядит дороже.')
              : tr('Both have the same price level on this measure.',
                  'По этому показателю уровень цен одинаковый.');
      message = tr(
          'In ${targetLevel.year}, the national consumer basket price level in ${countryIn(target)} was approximately ${formatNumber(ratio, decimals: 1)}% of the level in ${countryIn(origin)}. $direction',
          'По данным за ${targetLevel.year} уровень цен национальной потребительской корзины в ${countryIn(target)} составлял примерно ${formatNumber(ratio, decimals: 1)}% от уровня в ${countryIn(origin)}. $direction');
    }
    return Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xffe0edf5))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.compare_arrows_rounded, color: Color(0xff3e7da8)),
            const SizedBox(width: 10),
            Expanded(
                child: Text(t('priceLevel'),
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w700)))
          ]),
          if (targetLevel != null)
            bar(countryName(target), targetLevel, const Color(0xff258ecc)),
          if (sameYear)
            bar(countryName(origin!), originLevel!, const Color(0xff57a88d)),
          const SizedBox(height: 14),
          SelectableText('$message$uk', style: const TextStyle(height: 1.5)),
          const SizedBox(height: 10),
          Text(
              tr('This index does not show the exact cost of your rent, groceries or personal budget.',
                  'Этот индекс не показывает точную стоимость вашей аренды, продуктов или личного бюджета.'),
              style: const TextStyle(color: Color(0xff526e80), height: 1.4)),
          const SizedBox(height: 10),
          SelectableText(
              '${t('worldBank')}, WDI, PA.NUS.PRVT.PLI · ${targetLevel?.year ?? ''}\nhttps://data.worldbank.org/indicator/PA.NUS.PRVT.PLI',
              style: const TextStyle(
                  fontSize: 12, color: Color(0xff5b7183), height: 1.4)),
        ]));
  }

  Widget formPage(AppData data) {
    final currencies = data.countries
        .where((c) =>
            c.currency.isNotEmpty &&
            (englishCountries.containsKey(c.iso3) || c.currency == currency))
        .map((c) => c.currency)
        .toSet()
        .toList()
      ..sort();
    return Form(
        key: formKey,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
              tr('YOUR JOURNEY · ${formStep + 1} OF 3',
                  'ВАШЕ ПУТЕШЕСТВИЕ · ${formStep + 1} ИЗ 3'),
              style: const TextStyle(
                  color: Color(0xff387b9d),
                  fontWeight: FontWeight.w700,
                  letterSpacing: .6)),
          const SizedBox(height: 8),
          LinearProgressIndicator(
              value: (formStep + 1) / 3,
              minHeight: 7,
              borderRadius: BorderRadius.circular(9),
              backgroundColor: const Color(0xffd9edf8)),
          const SizedBox(height: 20),
          Text(
              formStep == 0
                  ? tr('Let’s start with you', 'Начнём с вас')
                  : formStep == 1
                      ? tr('Your income travels with you',
                          'Ваш доход отправится с вами')
                      : tr('Where will you go?', 'Куда вы отправитесь?'),
              style: const TextStyle(
                  fontFamily: 'Fredoka',
                  color: Color(0xff16658f),
                  fontSize: 29,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.5)),
          const SizedBox(height: 9),
          if (formStep == 0)
            Text(t('privacyShort'),
                style: const TextStyle(color: Color(0xff526e80), height: 1.5)),
          SizedBox(height: formStep == 0 ? 20 : 10),
          if (formStep == 0) ...[
            textField(t('age'), age, validateAge),
            if (ageTooYoung)
              Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 12),
                  child: Text(
                      tr('You must be 18 or older to continue.',
                          'Для продолжения вам должно быть 18 лет или больше.'),
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontWeight: FontWeight.w600))),
            choiceGroup(
                t('gender'),
                ['notSpecified', 'male', 'female', 'other']
                    .map((v) => choice(t(v), gender == v, () => gender = v))
                    .toList()),
            picker(data, true),
            if (currentCountry != null)
              Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(t('assess')),
                      subtitle: Text(t('assessHint')),
                      value: assessCurrent,
                      onChanged: (v) => setState(() => assessCurrent = v))),
            picker(data, false),
            if (showDestinationError)
              Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(t('chooseError'),
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error))),
          ],
          if (formStep == 1) ...[
            textField(t('income'), income, validateIncome, decimal: true),
            choiceGroup(
                t('currency'),
                currencies
                    .map((v) => choice(v, currency == v, () {
                          currency = v;
                          showCurrencyError = false;
                          currencyManuallyChosen = true;
                        }))
                    .toList(),
                description: tr(
                    'Choose the currency of your income. If you select a current country, we start with its currency. You can change it.',
                    'Выберите валюту дохода. Если текущая страна указана, сначала выбрана её валюта. Её можно изменить.')),
            TextButton.icon(
                icon: const Icon(Icons.currency_exchange),
                label: Text(tr('All currencies', 'Все валюты')),
                onPressed: () async {
                  final codes = data.countries
                      .map((c) => c.currency)
                      .where((v) => v.isNotEmpty)
                      .toSet()
                      .toList()
                    ..sort();
                  var filter = '';
                  final result = await showModalBottomSheet<String>(
                      context: context,
                      useSafeArea: true,
                      isScrollControlled: true,
                      showDragHandle: true,
                      builder: (ctx) => StatefulBuilder(builder: (ctx, update) {
                            final matches = codes
                                .where((code) =>
                                    code.contains(filter) ||
                                    data.countries.any((c) =>
                                        c.currency == code &&
                                        countryName(c)
                                            .toUpperCase()
                                            .contains(filter)))
                                .toList();
                            return Padding(
                                padding: EdgeInsets.fromLTRB(16, 0, 16,
                                    MediaQuery.viewInsetsOf(ctx).bottom),
                                child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      TextField(
                                          autofocus: true,
                                          decoration: InputDecoration(
                                              prefixIcon:
                                                  const Icon(Icons.search),
                                              hintText: tr(
                                                  'Currency code or country',
                                                  'Код валюты или страна')),
                                          onChanged: (q) => update(() =>
                                              filter = q.trim().toUpperCase())),
                                      Flexible(
                                          child: ListView.builder(
                                              shrinkWrap: true,
                                              itemCount: matches.length,
                                              itemBuilder: (_, i) => ListTile(
                                                  title: Text(matches[i]),
                                                  subtitle: Text(data.countries
                                                      .where((c) =>
                                                          c.currency ==
                                                          matches[i])
                                                      .map(countryName)
                                                      .take(2)
                                                      .join(' · ')),
                                                  trailing: matches[i] ==
                                                          currency
                                                      ? const Icon(
                                                          Icons.check_circle)
                                                      : null,
                                                  onTap: () => Navigator.pop(
                                                      ctx, matches[i])))),
                                      if (matches.isEmpty)
                                        Padding(
                                            padding: const EdgeInsets.all(18),
                                            child: Text(tr('No matches',
                                                'Совпадений нет')))
                                    ]));
                          }));
                  if (mounted && result != null)
                    setState(() {
                      currency = result;
                      currencyManuallyChosen = true;
                      showCurrencyError = false;
                    });
                }),
            if (showCurrencyError && currency.isEmpty)
              Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                      tr('Please choose your income currency to continue.',
                          'Для продолжения выберите валюту дохода.'),
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error))),
            choiceGroup(
                t('period'),
                ['monthly', 'yearly']
                    .map((v) => choice(t(v), yearly == (v == 'yearly'),
                        () => yearly = v == 'yearly'))
                    .toList()),
            choiceGroup(
                t('tax'),
                ['net', 'gross']
                    .map((v) => choice(t(v), afterTax == (v == 'net'),
                        () => afterTax = v == 'net'))
                    .toList()),
            if (!afterTax)
              Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Text(t('grossHint'),
                      style: const TextStyle(
                          color: Color(0xff8f5b37), height: 1.4))),
            if (afterTax)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: householdIncome,
                onChanged: (v) => setState(() => householdIncome = v ?? false),
                title: Text(tr(
                    'This is the total take-home income of my household',
                    'Это общий доход моей семьи после налогов')),
                subtitle: Text(tr(
                    'Enable to compare with household income statistics.',
                    'Включите для сравнения со статистикой доходов домохозяйств.')),
              ),
          ],
          if (formStep == 2) ...[
            textField(t('adults'), adults, (v) => validateInteger(v, 1, 100)),
            textField(
                t('children'), children, (v) => validateInteger(v, 0, 100)),
            Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Text(t('household'),
                    style: const TextStyle(
                        height: 1.4, color: Color(0xff657f90)))),
            choiceGroup(
                t('housing'),
                ['rent', 'own', 'exclude']
                    .map((v) => choice(t(v), housing == v, () => housing = v))
                    .toList()),
            Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Text(t('notUsed'),
                    style: const TextStyle(
                        height: 1.4, color: Color(0xff657f90)))),
          ],
          FilledButton(
              onPressed: formStep == 2 ? () => showResult(data) : nextStep,
              style: FilledButton.styleFrom(
                  padding: const EdgeInsets.all(17),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15))),
              child: Text(
                  formStep == 2 ? t('result') : tr('Continue', 'Продолжить'))),
          if (formStep > 0)
            TextButton(
                onPressed: () => setState(() => formStep--),
                child: Text(t('back'))),
        ]));
  }

  Widget purchasingPower(
      AppData data, Country origin, Country target, CurrencyRates? rates) {
    const id = 'PA.NUS.PRVT.PLI';
    final db = data.comparisons!;
    final common = db.common(id, origin.iso3, target.iso3);
    final a = db.display(id, origin.iso3), b = db.display(id, target.iso3);
    final year = common?.year ?? a?.year;
    final from = common?.first ?? a?.value, to = common?.second ?? b?.value;
    if (from == null ||
        to == null ||
        from <= 0 ||
        to <= 0 ||
        (common == null && a?.year != b?.year)) return const SizedBox.shrink();
    final ratio = from / to;
    final change = (ratio - 1) * 100;
    final pct = (change > 0 ? '+' : '') + change.toStringAsFixed(1) + '%';
    final monthly = monthlyIncome(
        double.parse(income.text.trim().replaceAll(',', '.')), yearly);
    final local = currency == target.currency
        ? monthly
        : rates?.convert(monthly, currency, target.currency);
    final estimated = [origin, target]
        .where((c) => db.estimate(id, c.iso3) != null)
        .map(countryName)
        .join(', ');
    final note = estimated.isEmpty
        ? ''
        : tr('Regional median estimate for ',
                'Региональная медиана, оценка для ') +
            estimated +
            '\n';
    final equivalent = local == null
        ? ''
        : tr('Monthly income needed to match your original buying power',
                'Для прежней покупательной способности в месяц потребуется') +
            ' · ' +
            formatNumber(local / ratio) +
            ' ' +
            target.currency +
            '\n';
    return card(
        tr('Purchasing power', 'Покупательная способность'),
        note +
            pct +
            ' · ' +
            tr('same income, national consumer basket',
                'при сохранении дохода, по национальной корзине') +
            '\n' +
            equivalent +
            'World Bank · PA.NUS.PRVT.PLI · ' +
            year.toString(),
        Icons.shopping_basket_outlined);
  }

  Widget picker(AppData data, bool origin) {
    final code = origin ? currentCountry : destinationCountry;
    return CountryCloud(
        key: ValueKey(origin),
        countries: data.countries,
        name: countryName,
        clearSelection: origin
            ? Align(
                alignment: Alignment.centerLeft,
                child: choice(t('notSet'), currentCountry == null, () {
                  currentCountry = null;
                  assessCurrent = false;
                  currency = '';
                  currencyManuallyChosen = false;
                }))
            : null,
        title: t(origin ? 'current' : 'destination'),
        selected: code == null ? null : data.country(code),
        russian: widget.russian,
        onPick: (c) => setState(() {
              if (origin) {
                currentCountry = c.iso3;
                currency = c.currency;
              } else {
                destinationCountry = c.iso3;
                showDestinationError = false;
                if (currentCountry != null && !currencyManuallyChosen)
                  currency = data.country(currentCountry!).currency;
              }
              if (origin) currencyManuallyChosen = false;
              activeSection = 0;
            }));
  }

  String incomeText(Country destination, CurrencyRates? rates, bool loading) {
    final value = double.parse(income.text.trim().replaceAll(',', '.'));
    final period =
        yearly ? t('yearly').toLowerCase() : t('monthly').toLowerCase();
    final tax = afterTax ? t('net').toLowerCase() : t('gross').toLowerCase();
    final entered = tr(
        'You entered: ${income.text.trim()} $currency $period, $tax.',
        'Вы указали: ${income.text.trim()} $currency $period, $tax.');
    final monthly = monthlyIncome(value, yearly);
    if (currency != destination.currency && loading)
      return '$entered\n\n${tr('Loading exchange rates…', 'Загружаем курсы валют…')}';
    if (destination.currency.isEmpty) return entered;
    final converted = currency == destination.currency
        ? monthly
        : rates?.convert(monthly, currency, destination.currency);
    if (converted == null)
      return '$entered\n\n${tr('An exchange rate for this currency pair is not available right now.', 'Курс для этой пары валют сейчас недоступен.')}';
    final amount = formatNumber(converted);
    final taxNote = afterTax ? '' : '\n\n${t('grossHint')}';
    if (currency == destination.currency)
      return '$entered\n\n${tr('Your income could look like this: $amount ${destination.currency} per month. The currencies match, so no exchange rate is needed.', 'Ваш доход мог бы выглядеть так: $amount ${destination.currency} в месяц. Валюта совпадает, обменный курс не требуется.')}$taxNote';
    final date = rates!.updatedAt
        .toUtc()
        .toIso8601String()
        .replaceFirst('T', ' ')
        .replaceFirst('.000Z', ' UTC');
    final cached = rates.fromCache
        ? tr('Cached rate.', 'Курс из кэша.')
        : tr('Latest fetched rate.', 'Полученный курс.');
    final stale = rates.isStale(DateTime.now())
        ? tr(' Warning: this rate is more than 3 days old.',
            ' Внимание: этому курсу больше трёх дней.')
        : '';
    return '$entered\n\n${tr('Your income could look like this: $amount ${destination.currency} per month.', 'Ваш доход мог бы выглядеть так: $amount ${destination.currency} в месяц.')}\n\n${tr('Indicative rate updated', 'Дата справочного курса')}: $date. $cached$stale$taxNote';
  }

  Widget resultPage(AppData data, CurrencyRates? rates, bool loading) {
    final target = data.country(destinationCountry!);
    final origin =
        currentCountry == null ? null : data.country(currentCountry!);
    final place = countryIn(target);
    final heading = tr('If you suddenly found yourself in $place…',
        'Если бы вы вдруг оказались в $place…');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (activeSection == 0 && countryBackgrounds.containsKey(target.iso3))
        Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 604),
                child: ScenarioCard(
                    key: ValueKey('scenario:${target.iso3}'),
                    countryCode: target.iso3,
                    image: countryBackgrounds[target.iso3]!,
                    heading: heading,
                    scenario: t('scenario'),
                    assumption: t('assumption'),
                    russian: widget.russian,
                    hintDismissed: scenarioHintDismissed,
                    onLearned: markScenarioHintLearned)))
      else if (activeSection == 0) ...[
        Text(t('scenario'),
            style: const TextStyle(
                color: Color(0xff387b9d),
                fontWeight: FontWeight.w700,
                letterSpacing: 1)),
        const SizedBox(height: 10),
        Text(heading,
            style: const TextStyle(
                fontFamily: 'Fredoka',
                color: Color(0xff16658f),
                fontSize: 29,
                height: 1.18,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        Text(t('assumption'),
            style: const TextStyle(height: 1.5, color: Color(0xff526e80))),
        const SizedBox(height: 24),
      ],
      const SizedBox(height: 12),
      SizedBox(key: sectionAnchor, height: 4),
      if (activeSection != 3)
        CountrySummary(
            active: activeSection,
            showTabs: false,
            data: data,
            target: target,
            origin: origin?.iso3 == target.iso3 ? null : origin,
            russian: widget.russian,
            inCountry: countryIn,
            name: countryName),
      if (activeSection == 3) ...[
        Text(
            tr('Your life in ' + countryName(target),
                'Ваши возможности · ' + countryName(target)),
            style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
                color: Color(0xff164e6b))),
        const SizedBox(height: 12),
        card(t('yourIncome'), incomeText(target, rates, loading),
            Icons.account_balance_wallet_outlined),
        if (currency != target.currency &&
            rates?.convert(1, currency, target.currency) != null)
          Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                  onPressed: () =>
                      launchUrl(Uri.https('www.exchangerate-api.com')),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('Rates By Exchange Rate API'))),
        if (origin != null &&
            origin.iso3 != target.iso3 &&
            data.comparisons != null)
          purchasingPower(data, origin, target, rates),
        if (target.currency.isNotEmpty)
          DestinationExpenses(
              key: ValueKey(target.iso3 +
                  currency +
                  housing +
                  income.text +
                  yearly.toString() +
                  afterTax.toString()),
              books: priceRequest ??= priceBooks(data.prices),
              iso: target.iso3,
              code: target.currency,
              name: countryName(target),
              russian: widget.russian,
              net: afterTax,
              housing: housing,
              loading: loading,
              db: data.comparisons,
              rates: rates,
              income: currency == target.currency
                  ? monthlyIncome(
                      double.parse(income.text.trim().replaceAll(',', '.')),
                      yearly)
                  : rates?.convert(
                      monthlyIncome(
                          double.parse(income.text.trim().replaceAll(',', '.')),
                          yearly),
                      currency,
                      target.currency)),
        if (householdIncome && afterTax) householdCard(data, target, rates),
        if (householdIncome &&
            afterTax &&
            origin != null &&
            assessCurrent &&
            origin.iso3 != target.iso3)
          householdCard(data, origin, rates, current: true),
        card(t('sources'), t('limitations'), Icons.info_outline),
      ],
    ]);
  }

  Widget householdCard(AppData data, Country country, CurrencyRates? rates,
      {bool current = false}) {
    final median =
        data.find(country.iso3, 'median_equivalised_disposable_income');
    final name = countryName(country);
    if (median == null) {
      return Text(
          tr('No household income benchmark for $name.',
              'Для страны «$name» нет ориентира по доходу семьи.'),
          style: const TextStyle(color: Color(0xff526e80)));
    }
    final amount = double.tryParse(income.text.trim().replaceAll(',', '.'));
    final converted = amount == null
        ? null
        : currency == country.currency
            ? amount
            : rates?.convert(amount, currency, country.currency);
    final people =
        (int.tryParse(adults.text) ?? 0) + (int.tryParse(children.text) ?? 0);
    final comparison = converted == null
        ? null
        : MedianIncome(
                country.iso3, country.currency, median.value, median.year)
            .compare(
            annualNetHouseholdIncome: converted * (yearly ? 1 : 12),
            people: people,
            incomeCurrency: country.currency,
            currentYear: DateTime.now().year,
            afterTax: afterTax,
            coversWholeHousehold: householdIncome,
          );
    final category = switch (comparison) {
      'below' => tr('Below the local median', 'Ниже местной медианы'),
      'around' =>
        tr('Around the local median', 'Примерно около местной медианы'),
      'above' => tr('Above the local median', 'Выше местной медианы'),
      _ => null,
    };
    final note = category ??
        (median.year < DateTime.now().year - 3
            ? tr('Older survey. A current comparison is unavailable.',
                'Обследование устарело. Текущее сравнение недоступно.')
            : tr(
                'Comparison requires total household income after tax and an available exchange rate.',
                'Для сравнения нужны общий доход семьи после налогов и доступный курс валют.'));
    return card(
        '${t(current ? 'currentIncome' : 'localIncome')} · $name',
        '${tr('Median equivalised disposable income', 'Медианный эквивалентный располагаемый доход')}: ${formatNumber(median.value / 12)} ${country.currency} / ${tr('month', 'месяц')} · OECD ${median.year}\n\n$note\n\n${tr('Household income is adjusted by the square root of household size. Comparison uses a ±10% range.', 'Доход семьи делится на квадратный корень из числа её членов. Диапазон около медианы составляет ±10%.')}',
        Icons.account_balance_wallet_outlined,
        source:
            'OECD Income Distribution Database · ${median.year}\nhttps://www.oecd.org/en/data/datasets/income-and-wealth-distribution-database.html');
  }

  Widget housingBenchmark(AppData data, Country country) {
    final burden = data.find(country.iso3, 'rent_burden');
    final consumption = data.find(country.iso3, 'household_consumption_ppp');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (burden != null)
        card(
            '${tr('Rent and everyday expenses', 'Аренда и повседневные расходы')} · ${countryName(country)}',
            '${tr('Median rent burden', 'Медианная доля дохода на аренду')}: ${formatNumber(burden.value, decimals: 1)}% · OECD ${burden.year}\n\n${tr('Share of household income spent on rent by renting households. This national survey does not estimate your rent or other expenses. City and dwelling size matter.', 'Доля дохода домохозяйства, уходящая на аренду по данным опроса арендаторов. Оценка вашей аренды и других расходов зависит от города и размера жилья.')}${country.iso3 == 'USA' ? tr(' The US measure uses gross income.', ' В США используется доход до налогов.') : country.iso3 == 'GBR' ? tr(' UK tax and housing-benefit treatment may differ.', ' В Великобритании учёт налогов и жилищных пособий может отличаться.') : ''}',
            Icons.home_outlined,
            source:
                'OECD Affordable Housing Database · HC1.2.1 · ${burden.year}\nhttps://www.oecd.org/en/data/datasets/oecd-affordable-housing-database.html'),
      if (consumption != null)
        card(
            '${tr('Consumption per person', 'Потребление на человека')} · ${countryName(country)}',
            '${formatNumber(consumption.value, decimals: 0)} ${tr('international dollars per year, PPP', 'международных долларов в год по ППС')} · ${consumption.year}\n\n${tr('National household and nonprofit consumption divided by population. This includes a broad range of goods and services and cannot predict your personal expenses.', 'Расходы домохозяйств и некоммерческих организаций на потребление в расчёте на жителя. Включают товары и услуги и не предсказывают личные расходы.')}',
            Icons.shopping_basket_outlined,
            source:
                'World Bank WDI · NE.CON.PCAP.PP.CD · ${consumption.year}\nhttps://data.worldbank.org/indicator/NE.CON.PCAP.PP.CD'),
      if (burden == null)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
              tr('No verified national rent-burden data for ${countryName(country)}. Personal rent requires city and housing details.',
                  'Нет проверенных данных о доле аренды для страны «${countryName(country)}». Для оценки личной аренды нужны город и параметры жилья.'),
              style: const TextStyle(color: Color(0xff526e80))),
        ),
    ]);
  }

  Widget aboutPage() =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t('aboutTitle'),
            style: const TextStyle(
                fontFamily: 'Fredoka',
                color: Color(0xff16658f),
                fontSize: 29,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 24),
        card(t('how'), '${t('assumption')}\n\n${t('howBody')}',
            Icons.lightbulb_outline),
        card(t('dataSources'), t('sourceBody'), Icons.source_outlined),
        card(t('privacy'), t('privacyBody'), Icons.lock_outline),
        OutlinedButton(
            onPressed: () => setState(() => page = returnPage),
            child: Text(t('back')))
      ]);
  @override
  Widget build(BuildContext context) => Scaffold(
        bottomNavigationBar: page == 2 ? resultNavigation() : null,
        appBar: page == 0
            ? null
            : AppBar(
                backgroundColor: const Color(0xffdff3ff),
                surfaceTintColor: Colors.transparent,
                title: const Text('what if...',
                    style: TextStyle(
                        fontFamily: 'Fredoka',
                        fontSize: 25,
                        fontWeight: FontWeight.w700,
                        color: Color(0xff1688d2))),
                bottom: page == 2
                    ? PreferredSize(
                        preferredSize: const Size.fromHeight(48),
                        child: FutureBuilder<AppData>(
                            future: dataFuture,
                            builder: (context, snap) {
                              final db = snap.data;
                              if (db == null) return const SizedBox(height: 48);
                              final codes = [
                                if (currentCountry != null &&
                                    currentCountry != destinationCountry)
                                  currentCountry!,
                                destinationCountry!
                              ];
                              return Container(
                                  height: 48,
                                  color: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12),
                                  child: Row(children: [
                                    for (final code in codes)
                                      Expanded(
                                          child: Container(
                                              margin: const EdgeInsets.symmetric(
                                                  horizontal: 3),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      vertical: 6,
                                                      horizontal: 8),
                                              decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                  color: code ==
                                                          destinationCountry
                                                      ? const Color(0xffe1f3ff)
                                                      : const Color(
                                                          0xffdef5eb)),
                                              child: Text(
                                                  countryName(db.country(code)),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: code ==
                                                              destinationCountry
                                                          ? const Color(0xff11618b)
                                                          : const Color(0xff176452))))),
                                    IconButton(
                                        tooltip: t('changeCountry'),
                                        icon: const Icon(Icons.travel_explore),
                                        onPressed: () => setState(() {
                                              formStep = 0;
                                              page = 1;
                                            })),
                                    IconButton(
                                        tooltip: t('changeData'),
                                        icon: const Icon(Icons.edit_outlined),
                                        onPressed: () => setState(() {
                                              formStep = 1;
                                              page = 1;
                                            }))
                                  ]));
                            }))
                    : null,
                actions: [
                    Semantics(
                        label: t('chooseLanguage'),
                        child: DropdownButtonHideUnderline(
                            child: DropdownButton<bool>(
                                value: widget.russian,
                                items: const [
                                  DropdownMenuItem(
                                      value: false, child: Text('English')),
                                  DropdownMenuItem(
                                      value: true, child: Text('Русский'))
                                ],
                                onChanged: (value) {
                                  if (value != null)
                                    widget.onLanguageChanged(value);
                                }))),
                    TextButton(onPressed: showAbout, child: Text(t('about'))),
                    const SizedBox(width: 8),
                  ]),
        body: FutureBuilder<AppData>(
            future: dataFuture,
            builder: (context, snapshot) {
              if (snapshot.hasError)
                return Center(
                    child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(t('loadError'))));
              if (!snapshot.hasData)
                return const Center(child: CircularProgressIndicator());
              final data = snapshot.data!;
              if (page == 0)
                return WelcomeScreen(
                    russian: widget.russian,
                    onLanguageChanged: widget.onLanguageChanged,
                    onStart: () => setState(() => page = 1),
                    onAbout: showAbout);
              return DecoratedBox(
                decoration: const BoxDecoration(
                    image: DecorationImage(
                        image: AssetImage('assets/welcome_sky.png'),
                        fit: BoxFit.cover)),
                child: SafeArea(
                    child: Center(
                        child: ConstrainedBox(
                            constraints: BoxConstraints(
                                maxWidth: page == 2 && currentCountry != null
                                    ? 1020
                                    : 680),
                            child: ListView(
                              controller: page == 2 ? resultsScroll : null,
                              key: ValueKey('$page:$formStep'),
                              padding:
                                  const EdgeInsets.fromLTRB(10, 12, 10, 24),
                              children: [
                                Container(
                                  padding: page == 2
                                      ? EdgeInsets.zero
                                      : const EdgeInsets.fromLTRB(
                                          16, 18, 16, 20),
                                  decoration: BoxDecoration(
                                      color: const Color(0xfff4fbff),
                                      borderRadius: BorderRadius.circular(26),
                                      border: Border.all(
                                          color: Colors.white, width: 2),
                                      boxShadow: const [
                                        BoxShadow(
                                            color: Color(0x293278a4),
                                            blurRadius: 20,
                                            offset: Offset(0, 8))
                                      ]),
                                  child: Material(
                                      type: MaterialType.transparency,
                                      child: page == 1
                                          ? formPage(data)
                                          : page == 2
                                              ? FutureBuilder<CurrencyRates?>(
                                                  future: ratesFuture,
                                                  builder: (context,
                                                          snapshot) =>
                                                      resultPage(
                                                          data,
                                                          snapshot.data,
                                                          snapshot.connectionState ==
                                                              ConnectionState
                                                                  .waiting))
                                              : aboutPage()),
                                ),
                              ],
                            )))),
              );
            }),
      );
}

class WelcomeScreen extends StatefulWidget {
  final bool russian;
  final ValueChanged<bool> onLanguageChanged;
  final VoidCallback onStart, onAbout;
  const WelcomeScreen(
      {super.key,
      required this.russian,
      required this.onLanguageChanged,
      required this.onStart,
      required this.onAbout});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController rotation =
      AnimationController(vsync: this, duration: const Duration(seconds: 72));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      rotation.stop();
    } else if (!rotation.isAnimating) {
      rotation.repeat();
    }
  }

  @override
  void dispose() {
    rotation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = Copy(widget.russian);
    return DecoratedBox(
      decoration: const BoxDecoration(
          image: DecorationImage(
              image: AssetImage('assets/welcome_sky.png'), fit: BoxFit.cover)),
      child: SafeArea(child: LayoutBuilder(builder: (context, constraints) {
        final globeSize = (constraints.maxHeight * .40)
            .clamp(100.0, (constraints.maxWidth * .91).clamp(100.0, 490.0));
        return Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: SingleChildScrollView(
                  child: ConstrainedBox(
                      constraints:
                          BoxConstraints(minHeight: constraints.maxHeight),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(22, 4, 22, 20),
                        child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Semantics(
                                        label: copy.get('chooseLanguage'),
                                        child: DropdownButtonHideUnderline(
                                            child: DropdownButton<bool>(
                                          value: widget.russian,
                                          dropdownColor:
                                              const Color(0xff278dce),
                                          iconEnabledColor: Colors.white,
                                          style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600),
                                          items: const [
                                            DropdownMenuItem(
                                                value: false,
                                                child: Text('English')),
                                            DropdownMenuItem(
                                                value: true,
                                                child: Text('Русский'))
                                          ],
                                          onChanged: (value) {
                                            if (value != null)
                                              widget.onLanguageChanged(value);
                                          },
                                        ))),
                                    TextButton(
                                        onPressed: widget.onAbout,
                                        child: Text(copy.get('about'),
                                            style: const TextStyle(
                                                color: Colors.white))),
                                  ]),
                              Semantics(
                                  label: 'What If...',
                                  image: true,
                                  child: ClipRect(
                                      child: Align(
                                          heightFactor: .60,
                                          child: Image.asset(
                                              'assets/what_if_logo.png',
                                              excludeFromSemantics: true,
                                              fit: BoxFit.contain)))),
                              const SizedBox(height: 12),
                              Text(copy.get('welcomeBody'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      fontFamily: 'Fredoka',
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 19,
                                      height: 1.3,
                                      shadows: [
                                        Shadow(
                                            color: Color(0x33075080),
                                            blurRadius: 8)
                                      ])),
                              const SizedBox(height: 8),
                              SizedBox(
                                  width: globeSize,
                                  height: globeSize,
                                  child: DecoratedBox(
                                      decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                                color: Color(0x6675d7ff),
                                                blurRadius: 30,
                                                spreadRadius: 5)
                                          ]),
                                      child: Semantics(
                                          label: widget.russian
                                              ? 'Планета Земля'
                                              : 'Planet Earth',
                                          child:
                                              EarthGlobe(rotation: rotation)))),
                              const SizedBox(height: 12),
                              ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 330),
                                  child: SizedBox(
                                      width: double.infinity,
                                      child: FilledButton(
                                        onPressed: widget.onStart,
                                        style: FilledButton.styleFrom(
                                            backgroundColor:
                                                const Color(0xffe9f7ff),
                                            foregroundColor:
                                                const Color(0xff1688d2),
                                            padding: const EdgeInsets.symmetric(
                                                vertical: 17),
                                            elevation: 5,
                                            shadowColor:
                                                const Color(0x553275a3),
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(50),
                                                side: const BorderSide(
                                                    color: Colors.white,
                                                    width: 3))),
                                        child: Text(copy.get('start'),
                                            style: const TextStyle(
                                                fontFamily: 'Fredoka',
                                                fontSize: 28,
                                                fontWeight: FontWeight.w700,
                                                height: 1)),
                                      ))),
                            ]),
                      )),
                )));
      })),
    );
  }
}

class EarthGlobe extends StatefulWidget {
  final Animation<double> rotation;
  const EarthGlobe({super.key, required this.rotation});
  @override
  State<EarthGlobe> createState() => _EarthGlobeState();
}

class _EarthGlobeState extends State<EarthGlobe> {
  late final Future<(ui.FragmentProgram, List<ui.Image>)> globe = loadGlobe();

  Future<(ui.FragmentProgram, List<ui.Image>)> loadGlobe() async {
    final program = await ui.FragmentProgram.fromAsset('shaders/earth.frag');
    final data = await rootBundle.load('assets/earth_nasa.png');
    final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    try {
      return (program, [(await codec.getNextFrame()).image]);
    } finally {
      codec.dispose();
    }
  }

  @override
  void dispose() {
    globe.then((value) {
      for (final image in value.$2) {
        image.dispose();
      }
    }, onError: (_) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<(ui.FragmentProgram, List<ui.Image>)>(
        future: globe,
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const SizedBox.expand();
          return CustomPaint(
              painter: _EarthPainter(snapshot.data!.$1.fragmentShader(),
                  snapshot.data!.$2, widget.rotation));
        },
      );
}

class _EarthPainter extends CustomPainter {
  final ui.FragmentShader shader;
  final List<ui.Image> frames;
  final Animation<double> rotation;
  _EarthPainter(this.shader, this.frames, this.rotation)
      : super(repaint: rotation);
  @override
  void paint(Canvas canvas, Size size) {
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, rotation.value)
      ..setImageSampler(0, frames.first);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(covariant _EarthPainter oldDelegate) =>
      oldDelegate.shader != shader ||
      oldDelegate.frames != frames ||
      oldDelegate.rotation != rotation;
}
