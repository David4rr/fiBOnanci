import 'package:flutter/material.dart';

/// Lightweight formatter converting `**bold**`, `# heading`, and `- /* ` bullets
/// into styled [TextSpan]s without external markdown dependencies.
Widget buildAiFormattedText(
  String text, {
  required TextStyle baseStyle,
  required Color boldColor,
  required Color bulletColor,
}) {
  final lines = text.split('\n');
  final spans = <InlineSpan>[];

  for (var i = 0; i < lines.length; i++) {
    if (i > 0) spans.add(const TextSpan(text: '\n'));
    final rawLine = lines[i];
    final headingMatch = RegExp(r'^#{1,3}\s+(.+)$').firstMatch(rawLine);
    if (headingMatch != null) {
      spans.add(_parseInlineBold(
        headingMatch.group(1)!,
        baseStyle.copyWith(fontWeight: FontWeight.w700, color: boldColor),
        boldColor,
      ));
      continue;
    }

    final bulletMatch = RegExp(r'^\s*[-*•]\s+(.+)$').firstMatch(rawLine);
    if (bulletMatch != null) {
      spans.add(TextSpan(
        text: '•  ',
        style: baseStyle.copyWith(fontWeight: FontWeight.w800, color: bulletColor),
      ));
      spans.add(_parseInlineBold(bulletMatch.group(1)!, baseStyle, boldColor));
      continue;
    }

    spans.add(_parseInlineBold(rawLine, baseStyle, boldColor));
  }

  return SelectableText.rich(
    TextSpan(style: baseStyle, children: spans),
  );
}

TextSpan _parseInlineBold(String line, TextStyle baseStyle, Color boldColor) {
  final boldRx = RegExp(r'\*\*(.+?)\*\*');
  final matches = boldRx.allMatches(line).toList();
  if (matches.isEmpty) {
    return TextSpan(text: line, style: baseStyle);
  }

  final children = <TextSpan>[];
  var cursor = 0;
  for (final m in matches) {
    if (m.start > cursor) {
      children.add(TextSpan(text: line.substring(cursor, m.start)));
    }
    children.add(TextSpan(
      text: m.group(1),
      style: baseStyle.copyWith(fontWeight: FontWeight.w700, color: boldColor),
    ));
    cursor = m.end;
  }
  if (cursor < line.length) {
    children.add(TextSpan(text: line.substring(cursor)));
  }
  return TextSpan(style: baseStyle, children: children);
}
