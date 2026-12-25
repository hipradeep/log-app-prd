import 'package:flutter/widgets.dart';

/// The kinds of content a note can be made of.
enum NoteBlockKind { text, quote, checklist }

/// Immutable, serializable representation of a note block.
class NoteBlockData {
  final NoteBlockKind kind;
  final String text;
  final bool isChecked;

  const NoteBlockData({
    required this.kind,
    required this.text,
    this.isChecked = false,
  });
}

/// Converts note content between the plain-text storage format and blocks.
///
/// The stored format stays human-readable Markdown-ish text, so existing
/// plain-text notes decode to a single text block and remain compatible:
/// - Text: lines as-is
/// - Quote / callout: each line prefixed with `> `
/// - Checklist: `- [ ] item` / `- [x] item`
class NoteBlockCodec {
  static final RegExp _checklistPattern = RegExp(r'^- \[( |x|X)\] ?(.*)$');
  static final RegExp _quotePattern = RegExp(r'^> ?(.*)$');

  static List<NoteBlockData> decode(String content) {
    if (content.isEmpty) {
      return const [NoteBlockData(kind: NoteBlockKind.text, text: '')];
    }

    final blocks = <NoteBlockData>[];
    final textLines = <String>[];
    final quoteLines = <String>[];

    void flushText() {
      if (textLines.isEmpty) return;
      blocks.add(NoteBlockData(kind: NoteBlockKind.text, text: textLines.join('\n')));
      textLines.clear();
    }

    void flushQuote() {
      if (quoteLines.isEmpty) return;
      blocks.add(NoteBlockData(kind: NoteBlockKind.quote, text: quoteLines.join('\n')));
      quoteLines.clear();
    }

    for (final line in content.split('\n')) {
      final checklist = _checklistPattern.firstMatch(line);
      if (checklist != null) {
        flushText();
        flushQuote();
        blocks.add(NoteBlockData(
          kind: NoteBlockKind.checklist,
          text: checklist.group(2) ?? '',
          isChecked: (checklist.group(1) ?? ' ').toLowerCase() == 'x',
        ));
        continue;
      }

      final quote = _quotePattern.firstMatch(line);
      if (quote != null) {
        flushText();
        quoteLines.add(quote.group(1) ?? '');
        continue;
      }

      flushQuote();
      textLines.add(line);
    }

    flushText();
    flushQuote();

    if (blocks.isEmpty) {
      blocks.add(const NoteBlockData(kind: NoteBlockKind.text, text: ''));
    }
    return blocks;
  }

  static String encode(Iterable<NoteBlockData> blocks) {
    return blocks.map((block) {
      switch (block.kind) {
        case NoteBlockKind.text:
          return block.text;
        case NoteBlockKind.quote:
          return block.text
              .split('\n')
              .map((line) => line.isEmpty ? '>' : '> $line')
              .join('\n');
        case NoteBlockKind.checklist:
          final text = block.text.replaceAll('\n', ' ');
          return '- [${block.isChecked ? 'x' : ' '}] $text';
      }
    }).join('\n');
  }
}

/// Editable block backing the note editor: owns its text controller and focus.
class NoteBlock {
  NoteBlock._({
    required this.id,
    required this.kind,
    required this.controller,
    required this.focusNode,
    required this.isChecked,
  });

  factory NoteBlock.fromData(NoteBlockData data) {
    return NoteBlock._(
      id: 'block_${_nextId++}',
      kind: data.kind,
      controller: TextEditingController(text: data.text),
      focusNode: FocusNode(),
      isChecked: data.isChecked,
    );
  }

  static int _nextId = 0;

  final String id;
  NoteBlockKind kind;
  final TextEditingController controller;
  final FocusNode focusNode;
  bool isChecked;

  NoteBlockData toData() => NoteBlockData(
        kind: kind,
        text: controller.text,
        isChecked: isChecked,
      );

  void dispose() {
    controller.dispose();
    focusNode.dispose();
  }
}
