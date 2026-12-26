// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'dart:async';
import 'app_data.dart';

class CountryCloud extends StatefulWidget {
  final List<Country> countries;
  final String Function(Country) name;
  final Widget? clearSelection;
  final Country? selected;
  final String title;
  final bool russian;
  final ValueChanged<Country> onPick;
  const CountryCloud(
      {super.key,
      this.clearSelection,
      required this.countries,
      required this.name,
      required this.selected,
      required this.title,
      required this.russian,
      required this.onPick});
  @override
  State<CountryCloud> createState() => _CountryCloudState();
}

class _CountryCloudState extends State<CountryCloud> {
  final input = TextEditingController();
  late final deck = [...widget.countries]..shuffle();
  bool changing = false;
  int start = 0;
  Timer? timer;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    timer?.cancel();
    if (!MediaQuery.disableAnimationsOf(context))
      timer = Timer.periodic(const Duration(seconds: 5), (_) {
        if (widget.selected == null &&
            input.text.isEmpty &&
            deck.length > 6 &&
            TickerMode.valuesOf(context).enabled)
          setState(() => start = (start + 4) % deck.length);
      });
  }

  @override
  void didUpdateWidget(CountryCloud oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected != oldWidget.selected) {
      input.clear();
      changing = false;
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = input.text.trim().toLowerCase();
    final filtered = widget.countries
        .where((c) => [widget.name(c), c.name, c.english, c.iso3, c.currency]
            .any((v) => v.toLowerCase().contains(query)))
        .toList();
    void choose(Country c) {
      input.clear();
      changing = false;
      FocusScope.of(context).unfocus();
      widget.onPick(c);
    }

    return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.title,
              style: const TextStyle(
                  fontFamily: 'Fredoka',
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xff215f82))),
          const SizedBox(height: 8),
          if (widget.clearSelection != null) widget.clearSelection!,
          if (widget.selected == null || changing)
            TextField(
                controller: input,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) {
                  if (filtered.length == 1) choose(filtered.first);
                },
                onTapOutside: (_) => FocusScope.of(context).unfocus(),
                autofocus: changing,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: widget.russian
                        ? 'Название страны или код'
                        : 'Country name or code',
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () => setState(input.clear)))),
          if (widget.selected != null && !changing)
            Material(
                color: const Color(0xffe3f4ff),
                borderRadius: BorderRadius.circular(16),
                child: ListTile(
                    leading: const Icon(Icons.check_circle_rounded,
                        color: Color(0xff168563)),
                    title: Text(widget.name(widget.selected!),
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Color(0xff114969))),
                    subtitle: Text(widget.selected!.iso3 +
                        ' · ' +
                        widget.selected!.currency),
                    trailing: const Icon(Icons.edit_outlined,
                        color: Color(0xff14618c)),
                    onTap: () => setState(() => changing = true)))
          else if (query.isNotEmpty)
            filtered.isEmpty
                ? Text(widget.russian ? 'Совпадений нет' : 'No matches')
                : SizedBox(
                    height: filtered.length.clamp(1, 4) * 56.0,
                    child: ListView.builder(
                        primary: false,
                        itemCount: filtered.length,
                        itemBuilder: (_, i) => ListTile(
                            title: Text(widget.name(filtered[i])),
                            trailing: Text(filtered[i].currency),
                            onTap: () => choose(filtered[i]))))
          else if (deck.isNotEmpty && widget.selected == null)
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: LayoutBuilder(
                    builder: (_, constraints) => Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              for (int i = 0; i < 4 && i < deck.length; i++)
                                Builder(builder: (_) {
                                  final c = deck[(start + i) % deck.length];
                                  return SizedBox(
                                      width: (constraints.maxWidth - 8) / 2,
                                      height: 52,
                                      child: TweenAnimationBuilder<double>(
                                          key: ValueKey(c.iso3),
                                          duration: const Duration(
                                              milliseconds: 1300),
                                          tween: Tween(
                                              begin: i.isEven ? -6 : 6, end: 0),
                                          builder: (_, v, child) =>
                                              Transform.translate(
                                                  offset: Offset(0, v),
                                                  child: child),
                                          child: ActionChip(
                                              backgroundColor: i.isEven
                                                  ? const Color(0xffd8f2ff)
                                                  : const Color(0xffe0f6ef),
                                              label: Text(widget.name(c),
                                                  maxLines: 2,
                                                  textAlign: TextAlign.center,
                                                  style: const TextStyle(
                                                      height: 1.1,
                                                      fontSize: 13),
                                                  overflow:
                                                      TextOverflow.ellipsis),
                                              onPressed: () => choose(c))));
                                })
                            ])))
        ]));
  }
}
