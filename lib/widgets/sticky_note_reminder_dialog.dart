import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/note_entity.dart';
import '../services/note_service.dart';
import '../theme/app_theme.dart';
import 'app_spacers.dart';

class StickyNoteReminderDialog extends StatefulWidget {
  final List<NoteEntity> reminders;
  final NoteService noteService;

  const StickyNoteReminderDialog({
    super.key,
    required this.reminders,
    required this.noteService,
  });

  @override
  State<StickyNoteReminderDialog> createState() => _StickyNoteReminderDialogState();
}

class _StickyNoteReminderDialogState extends State<StickyNoteReminderDialog>
    with SingleTickerProviderStateMixin {
  late final List<NoteEntity> _remaining;
  late final Map<String, int> _colorIndexById;
  late final AnimationController _dragController;

  Offset _dragOffset = Offset.zero;
  Animation<Offset>? _dragAnimation;
  bool _isDismissing = false;

  static const double _swipeDistanceThreshold = 110.0;
  static const double _swipeVelocityThreshold = 650.0;

  static const List<({Color card, Color label, Color title, Color body})> _lightPalettes = [
    (
      card: Color(0xFFFFFFFF),
      label: Color(0xFFC8744E),
      title: Color(0xFF111111),
      body: Color(0xFF475569),
    ),
    (
      card: Color(0xFFFFEFE6),
      label: Color(0xFFB8542D),
      title: Color(0xFF2B140B),
      body: Color(0xFF6B3E2E),
    ),
    (
      card: Color(0xFFF6E8F0),
      label: Color(0xFF9C4E73),
      title: Color(0xFF2A1220),
      body: Color(0xFF633B52),
    ),
    (
      card: Color(0xFFEAF3FF),
      label: Color(0xFF2F6DB5),
      title: Color(0xFF0F233D),
      body: Color(0xFF3E5B7D),
    ),
    (
      card: Color(0xFFEAF9F1),
      label: Color(0xFF267A56),
      title: Color(0xFF0E2B1E),
      body: Color(0xFF38614E),
    ),
  ];

  static const List<({Color card, Color label, Color title, Color body})> _darkPalettes = [
    (
      card: Color(0xFF1E293B),
      label: Color(0xFFE59876),
      title: Color(0xFFFFFFFF),
      body: Color(0xFFCBD5E1),
    ),
    (
      card: Color(0xFF3A241C),
      label: Color(0xFFF4A27E),
      title: Color(0xFFFFF1EB),
      body: Color(0xFFE6C5B8),
    ),
    (
      card: Color(0xFF36222E),
      label: Color(0xFFE09BBF),
      title: Color(0xFFFBF0F6),
      body: Color(0xFFDCC0D0),
    ),
    (
      card: Color(0xFF1D2C3F),
      label: Color(0xFF7CB8FF),
      title: Color(0xFFEFF6FF),
      body: Color(0xFFBFD4EC),
    ),
    (
      card: Color(0xFF1B3229),
      label: Color(0xFF6EE7B7),
      title: Color(0xFFECFDF5),
      body: Color(0xFFBBE0D0),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _remaining = List<NoteEntity>.from(widget.reminders);
    _colorIndexById = {
      for (int i = 0; i < _remaining.length; i++)
        _remaining[i].id: i % _lightPalettes.length,
    };
    _dragController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..addListener(_onDragAnimationTick);
  }

  @override
  void dispose() {
    _dragController.removeListener(_onDragAnimationTick);
    _dragController.dispose();
    super.dispose();
  }

  void _onDragAnimationTick() {
    final anim = _dragAnimation;
    if (anim != null) {
      setState(() {
        _dragOffset = anim.value;
      });
    }
  }

  void _onPanStart(DragStartDetails details) {
    if (_isDismissing) return;
    _dragController.stop();
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_isDismissing) return;
    setState(() {
      _dragOffset += details.delta;
    });
  }

  void _onPanEnd(DragEndDetails details) {
    if (_isDismissing) return;
    final velocityX = details.velocity.pixelsPerSecond.dx;
    final shouldDismiss = _dragOffset.dx.abs() > _swipeDistanceThreshold ||
        velocityX.abs() > _swipeVelocityThreshold;

    if (shouldDismiss) {
      final isRightSwipe = _dragOffset.dx.abs() > _swipeDistanceThreshold
          ? _dragOffset.dx > 0
          : velocityX > 0;
      _animateOutAndDismiss(acknowledge: isRightSwipe);
    } else {
      _animateBackToOrigin();
    }
  }

  void _animateBackToOrigin() {
    _dragAnimation = Tween<Offset>(
      begin: _dragOffset,
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _dragController, curve: Curves.easeOutBack),
    );
    _dragController.forward(from: 0);
  }

  Future<void> _animateOutAndDismiss({required bool acknowledge}) async {
    _isDismissing = true;
    final targetX = acknowledge ? 440.0 : -440.0;
    _dragAnimation = Tween<Offset>(
      begin: _dragOffset,
      end: Offset(targetX, _dragOffset.dy),
    ).animate(
      CurvedAnimation(parent: _dragController, curve: Curves.easeOutCubic),
    );
    await _dragController.forward(from: 0);
    if (!mounted) return;
    await _dismissTop(acknowledge: acknowledge);
    if (!mounted) return;
    setState(() {
      _dragOffset = Offset.zero;
      _isDismissing = false;
    });
  }

  Future<void> _dismissTop({required bool acknowledge}) async {
    if (_remaining.isEmpty) {
      Navigator.of(context).pop();
      return;
    }

    final current = _remaining.first;
    if (acknowledge) {
      await widget.noteService.acknowledgeReminder(current.id);
    }

    if (!mounted) return;
    _remaining.removeAt(0);
    if (_remaining.isEmpty) {
      Navigator.of(context).pop();
      return;
    }

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (_remaining.isEmpty) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palettes = isDark ? _darkPalettes : _lightPalettes;
    final borderColor = AppTheme.borderColor(context);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 28),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 340,
          maxHeight: MediaQuery.sizeOf(context).height * 0.74,
        ),
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            for (int i = _remaining.length - 1; i >= 0; i--)
              if (i > 0)
                IgnorePointer(
                  child: Transform.translate(
                    offset: Offset(
                      i.isOdd ? -10.0 : 10.0,
                      (i * -4.0).clamp(-16.0, 0.0),
                    ),
                    child: Transform.rotate(
                      angle: i.isOdd ? -0.055 : 0.055,
                      child: _FannedReminderCard(
                        note: _remaining[i],
                        palette: palettes[_colorIndexById[_remaining[i].id] ?? (i % palettes.length)],
                        borderColor: borderColor,
                      ),
                    ),
                  ),
                )
              else
                GestureDetector(
                  key: ValueKey('sticky_note_${_remaining[0].id}'),
                  onPanStart: _onPanStart,
                  onPanUpdate: _onPanUpdate,
                  onPanEnd: _onPanEnd,
                  child: Transform.translate(
                    offset: _dragOffset,
                    child: Transform.rotate(
                      angle: _dragOffset.dx * 0.001,
                      child: _FannedReminderCard(
                        note: _remaining[0],
                        palette: palettes[_colorIndexById[_remaining[0].id] ?? 0],
                        borderColor: borderColor,
                      ),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _FannedReminderCard extends StatelessWidget {
  final NoteEntity note;
  final ({Color card, Color label, Color title, Color body}) palette;
  final Color borderColor;

  const _FannedReminderCard({
    required this.note,
    required this.palette,
    required this.borderColor,
  });

  static const double _ruleStep = 30.0;
  static const double _textFontSize = 19.0;
  static const double _textHeightMultiplier = _ruleStep / _textFontSize;

  @override
  Widget build(BuildContext context) {
    final title = note.title.trim().isNotEmpty ? note.title.trim() : 'Reminder';
    final content = note.content.trim();
    const textStrut = StrutStyle(
      fontSize: _textFontSize,
      height: _textHeightMultiplier,
      forceStrutHeight: true,
    );

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 270),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderColor.withValues(alpha: 0.45), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _RuledPaperPainter(
              lineColor: palette.body.withValues(alpha: 0.14),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'REMINDER',
                    strutStyle: const StrutStyle(
                      fontSize: 13,
                      height: 20 / 13,
                      forceStrutHeight: true,
                    ),
                    style: GoogleFonts.kalam(
                      color: palette.label,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      fontSize: 13,
                      height: 20 / 13,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Flexible(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: title,
                              style: GoogleFonts.kalam(
                                color: palette.title,
                                fontSize: _textFontSize,
                                fontWeight: FontWeight.w400,
                                height: _textHeightMultiplier,
                                decoration: TextDecoration.underline,
                                decorationColor: palette.title,
                              ),
                            ),
                            if (content.isNotEmpty) ...[
                              TextSpan(
                                text: '  $content',
                                style: GoogleFonts.kalam(
                                  color: palette.body,
                                  fontSize: _textFontSize,
                                  fontWeight: FontWeight.w400,
                                  height: _textHeightMultiplier,
                                ),
                              ),
                            ],
                          ],
                        ),
                        strutStyle: textStrut,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RuledPaperPainter extends CustomPainter {
  final Color lineColor;

  const _RuledPaperPainter({required this.lineColor});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.0;

    // 24 (top pad) + 20 (label) + 10 (gap) = 54 text start; +24 baseline = 78
    const double startY = 78.0;
    const double step = 30.0;
    for (double y = startY; y < size.height - 20; y += step) {
      canvas.drawLine(Offset(20, y), Offset(size.width - 20, y), paint);
    }
  }

  @override
  bool shouldRepaint(_RuledPaperPainter oldDelegate) {
    return oldDelegate.lineColor != lineColor;
  }
}
