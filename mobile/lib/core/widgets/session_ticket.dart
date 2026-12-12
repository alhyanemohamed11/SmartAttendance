import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../utils/fr_format.dart';
import 'common.dart';

/// Carte de séance en forme de « ticket » (talon horaire + perforation).
class SessionTicket extends StatelessWidget {
  const SessionTicket({
    super.key,
    required this.seance,
    this.onTap,
    this.highlight = false,
  });

  final Seance seance;
  final VoidCallback? onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final s = seance;
    final stubColor = highlight ? AppColors.majorelleSoft : AppColors.sand;
    return Panel(
      padding: EdgeInsets.zero,
      onTap: onTap,
      borderColor: highlight ? AppColors.majorelle.fade(0.5) : AppColors.line,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 82,
              color: stubColor,
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    heure(s.debut),
                    style: AppText.mono(
                      15,
                      color: AppColors.ink,
                      weight: FontWeight.w700,
                    ),
                  ),
                  Container(
                    width: 1.5,
                    height: 14,
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    color: AppColors.inkMuted.fade(0.6),
                  ),
                  Text(
                    heure(s.fin),
                    style: AppText.mono(13, color: AppColors.inkMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(
              width: 14,
              child: CustomPaint(painter: _PerforationPainter()),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 14, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      s.module,
                      style: AppText.display(18),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${s.groupe} · ${s.salle}',
                      style: AppText.body(13, color: AppColors.inkSoft),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        if (s.validee)
                          StatusChip(
                            label: '${s.presents ?? 0}/${s.effectif} présents',
                            fg: AppColors.palm,
                            bg: AppColors.palmSoft,
                            icon: s.mode == null
                                ? Icons.check_rounded
                                : modeIcon(s.mode!),
                            dense: true,
                          )
                        else
                          const StatusChip(
                            label: 'Appel à faire',
                            fg: AppColors.saffronDark,
                            bg: AppColors.saffronSoft,
                            icon: Icons.radio_button_unchecked_rounded,
                            dense: true,
                          ),
                        const Spacer(),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.inkMuted,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PerforationPainter extends CustomPainter {
  const _PerforationPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final dash = Paint()
      ..color = AppColors.line
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    double y = 12;
    while (y < size.height - 12) {
      canvas.drawLine(Offset(x, y), Offset(x, y + 5), dash);
      y += 10;
    }
    final notch = Paint()..color = AppColors.sand;
    canvas.drawCircle(Offset(x, 0), 7, notch);
    canvas.drawCircle(Offset(x, size.height), 7, notch);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
