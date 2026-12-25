/// Part of a text, with the address it leads to if it is a link.
typedef TextPart = ({String text, Uri? link});

/// Splits [text] around its web and email addresses.
///
/// Only the clear cases: guessing that `weather.gov` is a website would also turn
/// ordinary words with a missing space into links.
List<TextPart> splitLinks(String text) {
  final parts = <TextPart>[];
  var end = 0;
  for (final match in _address.allMatches(text)) {
    final address = _withoutPunctuation(match[0]!);
    final link = _parse(address);
    if (link == null) continue;

    if (match.start > end) {
      parts.add((text: text.substring(end, match.start), link: null));
    }
    parts.add((text: address, link: link));
    end = match.start + address.length;
  }
  if (end < text.length) parts.add((text: text.substring(end), link: null));
  return parts;
}

/// Stops at anything outside ASCII, because Japanese puts no space after a link.
final _address = RegExp(
  r'\b(?:https?://|www\.)[^\s<>"\u0080-\uffff]+'
  r'|\b[a-z0-9._%+-]+@[a-z0-9-]+(?:\.[a-z0-9-]+)+',
  caseSensitive: false,
);

/// Leaves out what belongs to the sentence around it, such as a full stop.
String _withoutPunctuation(String address) {
  var end = address.length;
  while (end > 0) {
    final last = address[end - 1];
    final isSentence = '.,;:!?\'*'.contains(last);
    // A closing bracket is part of the address if it was also opened there.
    final isStrayBracket =
        last == ')' && !address.substring(0, end).contains('(');
    if (!isSentence && !isStrayBracket) break;
    end--;
  }
  return address.substring(0, end);
}

Uri? _parse(String address) {
  final lower = address.toLowerCase();
  if (!lower.startsWith('http') && !lower.startsWith('www.')) {
    return Uri(scheme: 'mailto', path: address);
  }
  final link = Uri.tryParse(
    lower.startsWith('www.') ? 'https://$address' : address,
  );
  return link != null && link.host.contains('.') ? link : null;
}
