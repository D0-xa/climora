import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:climora/format/links.dart';
import 'package:climora/l10n/l10n.dart';
import 'package:climora/state/services.dart';
import 'package:climora/theme/climora_colors.dart';

/// Text whose web and email addresses can be tapped.
class LinkedText extends ConsumerStatefulWidget {
  const LinkedText(this.text, {super.key});

  final String text;

  @override
  ConsumerState<LinkedText> createState() => _LinkedTextState();
}

class _LinkedTextState extends ConsumerState<LinkedText> {
  /// Each with what handles its taps, which has to be disposed of.
  late List<(TextPart, TapGestureRecognizer?)> _parts;

  @override
  void initState() {
    super.initState();
    _parts = _split();
  }

  @override
  void didUpdateWidget(LinkedText old) {
    super.didUpdateWidget(old);
    if (widget.text == old.text) return;
    _disposeTaps();
    _parts = _split();
  }

  @override
  void dispose() {
    _disposeTaps();
    super.dispose();
  }

  List<(TextPart, TapGestureRecognizer?)> _split() => [
    for (final part in splitLinks(widget.text))
      (
        part,
        switch (part.link) {
          final link? => TapGestureRecognizer()..onTap = () => _open(link),
          null => null,
        },
      ),
  ];

  void _disposeTaps() {
    for (final (_, tap) in _parts) {
      tap?.dispose();
    }
  }

  Future<void> _open(Uri link) async {
    final texts = context.texts;
    final messages = ScaffoldMessenger.of(context);
    if (await ref.read(openLinkProvider)(link)) return;
    messages
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(texts.cannotOpenLink)));
  }

  @override
  Widget build(BuildContext context) {
    final color = context.colors.link;
    final style = TextStyle(
      color: color,
      decoration: TextDecoration.underline,
      decorationColor: color,
    );
    return Text.rich(
      TextSpan(
        children: [
          for (final (part, tap) in _parts)
            TextSpan(
              text: part.text,
              style: tap == null ? null : style,
              recognizer: tap,
            ),
        ],
      ),
    );
  }
}
