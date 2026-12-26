import 'dart:math' as math;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// These are descriptions of the illustrations, not claims that they are photos.
const scenarioDescriptions = <String, (String, String)>{
  'USA': (
    'The Statue of Liberty rises above the water, with a skyline inspired by New York in the distance. Autumn leaves frame the scene.',
    'Статуя Свободы возвышается над водой, а вдали виднеется силуэт города, вдохновлённый Нью-Йорком. Сцену обрамляют осенние листья.'
  ),
  'RUS': (
    'A scene inspired by Moscow brings together the colourful domes of Saint Basil’s Cathedral, Kremlin towers and the river at sunset.',
    'Сцена, вдохновлённая Москвой, объединяет красочные купола храма Василия Блаженного, башни Кремля и реку на закате.'
  ),
  'GBR': (
    'The illustration suggests London: the Palace of Westminster and its clock tower, often called Big Ben, stand beside the Thames.',
    'Иллюстрация напоминает Лондон: Вестминстерский дворец и его часовую башню, которую часто называют Биг-Беном, на берегу Темзы.'
  ),
  'URY': (
    'A coastal scene inspired by Uruguay shows a lighthouse, a waterfront promenade and historic-looking buildings in the evening light.',
    'Приморская сцена, вдохновлённая Уругваем: маяк, набережная и здания в историческом стиле в вечернем свете.'
  ),
  'ZAF': (
    'A view inspired by Cape Town features the flat-topped Table Mountain, the coastline and protea flowers in the foreground.',
    'Вид, вдохновлённый Кейптауном: плоская вершина Столовой горы, побережье и цветы протеи на переднем плане.'
  ),
  'POL': (
    'The scene is inspired by Kraków’s historic square and the distinctive towers of St. Mary’s Basilica.',
    'Сцена вдохновлена исторической площадью Кракова и узнаваемыми башнями Мариацкого костёла.'
  ),
  'NZL': (
    'Mountains, a fjord and lush ferns suggest New Zealand’s landscapes. A kiwi bird appears among the plants.',
    'Горы, фьорд и пышные папоротники напоминают пейзажи Новой Зеландии. Среди растений видна птица киви.'
  ),
  'CAN': (
    'A mountain lake, conifer forest and colourful maple leaves evoke Canadian landscapes in autumn.',
    'Горное озеро, хвойный лес и разноцветные кленовые листья напоминают осенние пейзажи Канады.'
  ),
  'CHN': (
    'The Great Wall winds across green hills in this imagined landscape, with blossoms in the foreground.',
    'На воображаемом пейзаже Великая Китайская стена извивается по зелёным холмам; на переднем плане — цветущие ветви.'
  ),
  'MNG': (
    'Horses graze on a wide steppe beside a ger, a traditional portable dwelling associated with Mongolia.',
    'Лошади пасутся в широкой степи рядом с юртой — традиционным переносным жилищем, связанным с Монголией.'
  ),
};

class ScenarioCard extends StatefulWidget {
  final String countryCode, image, heading, scenario, assumption;
  final bool russian, hintDismissed;
  final VoidCallback onLearned;
  const ScenarioCard(
      {super.key,
      required this.countryCode,
      required this.image,
      required this.heading,
      required this.scenario,
      required this.assumption,
      required this.russian,
      required this.hintDismissed,
      required this.onLearned});

  @override
  State<ScenarioCard> createState() => _ScenarioCardState();
}

class _ScenarioCardState extends State<ScenarioCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController turn = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 500));
  bool showingBack = false;

  void flip() {
    if (turn.isAnimating) return;
    final returning = showingBack;
    setState(() => showingBack = !showingBack);
    if (MediaQuery.disableAnimationsOf(context)) {
      turn.value = showingBack ? 1 : 0;
      if (returning) widget.onLearned();
    } else if (showingBack) {
      turn.forward();
    } else {
      turn.reverse().then((_) {
        if (mounted) widget.onLearned();
      });
    }
  }

  @override
  void dispose() {
    turn.dispose();
    super.dispose();
  }

  Widget flipButton(bool back, bool compact) {
    final label = back
        ? (widget.russian ? 'Вернуть лицевую сторону' : 'Back to scenario')
        : (widget.russian ? 'Об этой картинке' : 'About this picture');
    final icon =
        back ? Icons.flip_to_front_rounded : Icons.flip_camera_android_outlined;
    // Keep the affordance compact from the first visit: tooltip and semantics explain it,
    // while the icon remains easy to tap without enlarging or changing the card layout.
    return IconButton(
            key: const ValueKey('scenario-flip'),
            onPressed: flip,
            tooltip: label,
            icon: Icon(icon),
            color: Colors.white,
            style: IconButton.styleFrom(
                backgroundColor: const Color(0x77071d28),
                minimumSize: const Size(48, 48)));
  }

  BoxDecoration imageDecoration() => BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      image: DecorationImage(
          image: AssetImage(widget.image),
          fit: BoxFit.cover,
          alignment: Alignment.centerRight));
  static const shade = BoxDecoration(
      gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xe0122128), Color(0xb5122128), Color(0x99122128)]));

  Widget front(bool hidden, bool compact, double angle) => ExcludeSemantics(
        excluding: hidden,
        child: IgnorePointer(
            ignoring: hidden,
            child: Opacity(
                opacity: hidden ? 0 : 1,
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, .001)
                    ..rotateY(angle),
                  child: Container(
                    key: const ValueKey('scenario-front'),
                    clipBehavior: Clip.antiAlias,
                    decoration: imageDecoration(),
                    child: Container(
                        decoration: shade,
                        child: Stack(children: [
                          Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(20, 24, 20, 24),
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(widget.scenario,
                                        style: const TextStyle(
                                            color: Color(0xffe1f5e5),
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 1)),
                                    const SizedBox(height: 10),
                                    Text(widget.heading,
                                        style: const TextStyle(
                                            fontFamily: 'Fredoka',
                                            color: Colors.white,
                                            fontSize: 29,
                                            height: 1.18,
                                            fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 14),
                                    Text(widget.assumption,
                                        style: const TextStyle(
                                            height: 1.5, color: Colors.white)),
                                  ])),
                          Positioned(
                              top: 0,
                              right: 2,
                              child: Offstage(
                                  offstage: hidden,
                                  child: flipButton(false, compact))),
                        ])),
                  ),
                ))),
      );

  Widget back(bool compact, double angle) {
    final description = scenarioDescriptions[widget.countryCode];
    final body = description == null
        ? (widget.russian
            ? 'Описание этой иллюстрации пока недоступно.'
            : 'A description of this illustration is not available yet.')
        : widget.russian
            ? description.$2
            : description.$1;
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, .001)
        ..rotateY(angle - math.pi),
      child: Container(
        key: const ValueKey('scenario-back'),
        clipBehavior: Clip.antiAlias,
        decoration: imageDecoration(),
        child: Container(
            decoration: shade,
            child: Stack(children: [
              Positioned.fill(
                  child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                      child: SingleChildScrollView(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Padding(
                                padding:
                                    EdgeInsets.only(right: compact ? 94 : 145),
                                child: Text(
                                    widget.russian
                                        ? 'ОБ ЭТОЙ КАРТИНКЕ'
                                        : 'ABOUT THIS PICTURE',
                                    style: const TextStyle(
                                        color: Color(0xffe1f5e5),
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1))),
                            const SizedBox(height: 8),
                            Text(body,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    height: 1.35)),
                            const SizedBox(height: 6),
                            Text(
                                widget.russian
                                    ? 'Иллюстрация, не фотография.'
                                    : 'Illustration, not a photograph.',
                                style: const TextStyle(
                                    color: Color(0xffdbebee),
                                    fontSize: 11,
                                    height: 1.3)),
                          ])))),
              Positioned(top: 0, right: 2, child: flipButton(true, compact)),
            ])),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: LayoutBuilder(
            builder: (context, constraints) => AnimatedBuilder(
                  animation: turn,
                  builder: (context, _) {
                    final showBack = turn.value >= .5;
                    final angle = turn.value * math.pi;
                    final compact = constraints.maxWidth < 330;
                    return Stack(children: [
                      front(showBack, compact, angle),
                      if (showBack)
                        Positioned.fill(child: back(compact, angle)),
                    ]);
                  },
                )),
      );
}
