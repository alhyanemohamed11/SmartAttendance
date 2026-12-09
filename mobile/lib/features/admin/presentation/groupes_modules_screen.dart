import 'package:flutter/material.dart';

import '../../../core/mock/mock_data.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/fr_format.dart';
import '../../../core/widgets/common.dart';

class GroupesModulesScreen extends StatefulWidget {
  const GroupesModulesScreen({super.key});

  @override
  State<GroupesModulesScreen> createState() => _GroupesModulesScreenState();
}

class _GroupesModulesScreenState extends State<GroupesModulesScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const AppTopBar(title: 'Groupes & modules', subtitle: 'Filière Sécurité IT · 2026/2027'),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.paper,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(
                  children: [
                    for (final (i, label) in const [(0, 'Groupes'), (1, 'Modules'), (2, 'Affectations')])
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _tab = i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: _tab == i ? AppColors.ink : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              label,
                              style: AppText.body(13, weight: FontWeight.w700, color: _tab == i ? AppColors.paper : AppColors.inkSoft),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: switch (_tab) {
                  0 => _groupes(),
                  1 => _modules(),
                  _ => _affectations(),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _groupes() => ListView(
        key: const ValueKey('g'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          for (final g in MockData.groupes)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                child: Row(
                  children: [
                    AttendanceRing(
                      value: g.taux,
                      size: 54,
                      stroke: 5,
                      color: AppColors.majorelle,
                      child: Text(pourcent(g.taux), style: AppText.mono(11, color: AppColors.ink, weight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(g.libelle, style: AppText.display(18)),
                          const SizedBox(height: 3),
                          Text('${g.filiere} · ${g.effectif} étudiants', style: AppText.body(13, color: AppColors.inkSoft)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted),
                  ],
                ),
              ),
            ),
        ],
      );

  Widget _modules() => ListView(
        key: const ValueKey('m'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          for (final m in MockData.modules)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(12)),
                      child: Text(m.code, style: AppText.mono(12, color: AppColors.saffron, weight: FontWeight.w700)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.libelle, style: AppText.body(15, weight: FontWeight.w700)),
                          Text('${m.filiere} · ${m.heures} h', style: AppText.body(12.5, color: AppColors.inkSoft)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );

  Widget _affectations() => ListView(
        key: const ValueKey('a'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          for (final a in MockData.affectations)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.prof, style: AppText.body(15, weight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Flexible(child: StatusChip(label: a.module, fg: AppColors.majorelle, bg: AppColors.majorelleSoft, dense: true)),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 6),
                                child: Icon(Icons.arrow_forward_rounded, size: 14, color: AppColors.inkMuted),
                              ),
                              StatusChip(label: a.groupe, fg: AppColors.saffronDark, bg: AppColors.saffronSoft, dense: true),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
}
