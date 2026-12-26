import 'package:flutter_test/flutter_test.dart';
import 'package:what_if/app_data.dart';
import 'package:what_if/comparison_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('pairs use latest shared year and reject incompatible measures', () {
    final data = ComparisonData({
      'price': {'comparison': 'same_year'},
      'rent': {'comparison': 'limited'},
    }, {
      'price': {
        'CAN': {'2023': 90, '2025': 95},
        'USA': {'2023': 100, '2024': 100},
      },
      'rent': {
        'CAN': {'2023': 20},
        'USA': {'2023': 25},
      },
    });
    final pair = data.common('price', 'CAN', 'USA')!;
    expect(pair.year, 2023);
    expect(pair.first, 90);
    expect(pair.second, 100);
    expect(data.common('rent', 'CAN', 'USA'), isNull);
    expect(data.common('price', 'CAN', 'MNG'), isNull);
  });

  test('bundled comparison series cover all app countries', () async {
    final data = await AppData.load();
    expect(data.countries.length, 250);
    expect(data.countries.every((c)=>c.destination),isTrue);
    expect(data.country('DEU').currency,'EUR');
    final db=data.comparisons!;
    for(final key in ['NY.GDP.PCAP.CD','EN.ATM.PM25.MC.M3','SL.UEM.TOTL.ZS','SE.XPD.TOTL.GD.ZS','SH.XPD.CHEX.PC.CD','PA.NUS.PRVT.PLI']){
      final de=db.latest(key,'DEU')!;
      expect(db.rank(key,'DEU',de.year),isNotNull);
      for(final c in data.countries){
        final e=db.estimate(key,c.iso3);
        if(e==null)continue;
        expect(db.latest(key,c.iso3),isNull);
        expect(db.rank(key,c.iso3,e['year']),isNull);
        expect(db.display(key,c.iso3)!.value,e['value']);
      }
    }
    for (final country in data.countries.where((c) => [
          'RUS',
          'USA',
          'GBR',
          'ZAF',
          'POL',
          'URY',
          'CAN',
          'NZL',
          'MNG',
          'CHN',
          'AUS'
        ].contains(c.iso3))) {
      final pair =
          data.comparisons!.common('PA.NUS.PRVT.PLI', country.iso3, 'USA');
      expect(pair, isNotNull, reason: country.iso3);
      expect(pair!.second, closeTo(100, 0.01));
    }
    expect(data.comparisons!.common('VC.IHR.PSRC.P5', 'RUS', 'ZAF'), isNotNull);
    for (final country in data.countries.where((c) => [
          'RUS',
          'USA',
          'GBR',
          'ZAF',
          'POL',
          'URY',
          'CAN',
          'NZL',
          'MNG',
          'CHN',
          'AUS'
        ].contains(c.iso3))) {
      for (final metric in [
        'human_development_index',
        'PA.NUS.PRVT.PLI',
        'gdp_per_capita_ppp',
        'life_expectancy_at_birth',
        'temperature',
      ]) {
        final point = data.comparisons!.latest(metric, country.iso3)!;
        final rank = data.comparisons!.rank(metric, country.iso3, point.year);
        expect(rank, isNotNull, reason: country.iso3 + ' ' + metric);
        expect(rank!.rank, inInclusiveRange(1, rank.count));
      }
    }
    expect(
        data.comparisons!.rank('human_development_index', 'RUS', 2025)!.method,
        'published');
    expect(
        data.comparisons!.rank('human_development_index', 'XXX', 2025), isNull);
    expect(
        data.comparisons!
            .common('median_equivalised_disposable_income', 'CAN', 'USA'),
        isNull);
  });
}
