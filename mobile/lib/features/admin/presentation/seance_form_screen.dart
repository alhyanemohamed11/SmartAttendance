import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/models.dart';
import '../../../core/models/requests.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/fr_format.dart';
import '../../../core/widgets/common.dart';
import '../application/gestion_providers.dart';
import '../application/gestion_validators.dart';
import '../data/gestion_repository.dart';
import 'gestion_widgets.dart';

/// Création d'une séance par l'administrateur : `POST /api/seances`.
///
/// Le professeur proposé dépend du couple module + groupe : il faut une
/// affectation existante (sinon le serveur répond 409 `affectation_inexistante`).
class SeanceFormScreen extends ConsumerStatefulWidget {
  const SeanceFormScreen({super.key});

  @override
  ConsumerState<SeanceFormScreen> createState() => _SeanceFormScreenState();
}

class _SeanceFormScreenState extends ConsumerState<SeanceFormScreen> {
  final _salle = TextEditingController();
  String? _moduleId;
  String? _groupeId;
  String? _profId;
  late DateTime _date = _aujourdhui();
  TimeOfDay _debut = const TimeOfDay(hour: 8, minute: 30);
  TimeOfDay _fin = const TimeOfDay(hour: 10, minute: 15);
  bool _submitted = false;
  bool _loading = false;
  String? _error;

  static DateTime _aujourdhui() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void dispose() {
    _salle.dispose();
    super.dispose();
  }

  DateTime _combiner(TimeOfDay t) =>
      DateTime(_date.year, _date.month, _date.day, t.hour, t.minute);

  String _hhmm(TimeOfDay t) => '${deux(t.hour)}:${deux(t.minute)}';

  Future<void> _choisirDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (d != null) setState(() => _date = DateTime(d.year, d.month, d.day));
  }

  Future<void> _choisirHeure({required bool debut}) async {
    final t = await showTimePicker(
      context: context,
      initialTime: debut ? _debut : _fin,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (t == null) return;
    setState(() {
      if (debut) {
        _debut = t;
        // Si la fin n'est plus valable, on la décale d'1 h 45 après le début.
        if (!_combiner(_fin).isAfter(_combiner(_debut))) {
          final f = _combiner(_debut).add(const Duration(minutes: 105));
          _fin = TimeOfDay(hour: f.hour, minute: f.minute);
        }
      } else {
        _fin = t;
      }
    });
  }

  Future<void> _enregistrer() async {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _submitted = true;
      _error = null;
    });
    final debut = _combiner(_debut);
    final fin = _combiner(_fin);
    if (_moduleId == null ||
        _groupeId == null ||
        _profId == null ||
        validerObligatoire(_salle.text) != null ||
        validerCreneau(debut, fin) != null) {
      return;
    }

    setState(() => _loading = true);
    try {
      await ref
          .read(gestionRepositoryProvider)
          .creerSeance(
            SeanceCreate(
              moduleId: _moduleId!,
              groupeId: _groupeId!,
              professeurId: _profId,
              salle: _salle.text,
              debut: debut,
              fin: fin,
            ),
          );
      ref.invalidate(seancesAdminProvider);
      if (!mounted) return;
      showToast(context, 'Séance créée · ${jourLong(debut)} ${heure(debut)}');
      context.pop();
    } on GestionException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Une erreur est survenue. Réessayez.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final modulesV = ref.watch(modulesProvider);
    final groupesV = ref.watch(groupesProvider);
    final affV = ref.watch(affectationsProvider);
    final modules = donnees(modulesV);
    final groupes = donnees(groupesV);
    final affectations = donnees(affV);
    final pret = modules != null && groupes != null && affectations != null;
    final echec = modulesV.hasError || groupesV.hasError || affV.hasError;

    void recharger() {
      ref.invalidate(modulesProvider);
      ref.invalidate(groupesProvider);
      ref.invalidate(affectationsProvider);
    }

    if (echec) {
      return GestionFormScaffold(
        title: 'Nouvelle séance',
        subtitle: 'Planification',
        submitLabel: 'Créer la séance',
        onSubmit: null,
        children: [
          const SizedBox(height: 20),
          EmptyState(
            icon: Icons.cloud_off_rounded,
            title: 'Chargement impossible',
            message: messageErreur(
              modulesV.error ?? groupesV.error ?? affV.error ?? '',
            ),
          ),
          SecondaryButton(
            label: 'Réessayer',
            icon: Icons.refresh_rounded,
            onPressed: recharger,
          ),
        ],
      );
    }
    if (!pret) {
      return const GestionFormScaffold(
        title: 'Nouvelle séance',
        subtitle: 'Planification',
        submitLabel: 'Créer la séance',
        onSubmit: null,
        children: [SizedBox(height: 20), SkeletonList(count: 4, height: 76)],
      );
    }

    final profsPossibles = (_moduleId != null && _groupeId != null)
        ? affectations
              .where((a) => a.moduleId == _moduleId && a.groupeId == _groupeId)
              .toList()
        : <Affectation>[];
    final creneauErreur = validerCreneau(_combiner(_debut), _combiner(_fin));

    return GestionFormScaffold(
      title: 'Nouvelle séance',
      subtitle: 'Planification',
      submitLabel: 'Créer la séance',
      loading: _loading,
      error: _error,
      onSubmit: _enregistrer,
      children: [
        const FormLabel('Module'),
        ChoiceWrap<ModuleInfo>(
          items: modules,
          idOf: (m) => m.id,
          labelOf: (m) => m.libelle,
          selectedId: _moduleId,
          emptyText: 'Aucun module : créez-en un d\u2019abord.',
          onSelected: (m) => setState(() {
            _moduleId = m.id;
            _profId = null;
          }),
          errorText: _submitted && _moduleId == null
              ? 'Choisissez un module.'
              : null,
        ),
        const FormLabel('Groupe'),
        ChoiceWrap<Groupe>(
          items: groupes,
          idOf: (g) => g.id,
          labelOf: (g) => g.libelle,
          selectedId: _groupeId,
          emptyText: 'Aucun groupe : créez-en un d\u2019abord.',
          onSelected: (g) => setState(() {
            _groupeId = g.id;
            _profId = null;
          }),
          errorText: _submitted && _groupeId == null
              ? 'Choisissez un groupe.'
              : null,
        ),
        const FormLabel('Professeur'),
        if (_moduleId == null || _groupeId == null)
          Text(
            'Choisissez d\u2019abord un module et un groupe.',
            style: AppText.body(13.5, color: AppColors.inkSoft),
          )
        else if (profsPossibles.isEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const InfoBanner(
                icon: Icons.warning_amber_rounded,
                color: AppColors.saffronDark,
                background: AppColors.saffronSoft,
                text: 'Aucun professeur n\u2019est affecté à ce module pour ce groupe.',
              ),
              const SizedBox(height: 10),
              SecondaryButton(
                label: 'Créer l\u2019affectation',
                icon: Icons.add_rounded,
                onPressed: () => context.push('/admin/affectations/nouvelle'),
              ),
            ],
          )
        else
          ChoiceWrap<Affectation>(
            items: profsPossibles,
            idOf: (a) => a.professeurId,
            labelOf: (a) => a.prof,
            selectedId: _profId,
            onSelected: (a) => setState(() => _profId = a.professeurId),
            errorText: _submitted && _profId == null
                ? 'Choisissez un professeur.'
                : null,
          ),
        const FormLabel('Date et horaires'),
        PickerTile(
          icon: Icons.event_rounded,
          label: 'Date',
          value: jourLong(_date),
          onTap: _choisirDate,
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: PickerTile(
                icon: Icons.schedule_rounded,
                label: 'Début',
                value: _hhmm(_debut),
                onTap: () => _choisirHeure(debut: true),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: PickerTile(
                icon: Icons.schedule_rounded,
                label: 'Fin',
                value: _hhmm(_fin),
                onTap: () => _choisirHeure(debut: false),
              ),
            ),
          ],
        ),
        if (creneauErreur != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              creneauErreur,
              style: AppText.body(
                12,
                color: AppColors.terracotta,
                weight: FontWeight.w600,
              ),
            ),
          ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Salle',
          controller: _salle,
          hint: 'Salle B12',
          icon: Icons.meeting_room_outlined,
          errorText: _submitted ? validerObligatoire(_salle.text) : null,
          onChanged: (_) {
            if (_submitted) setState(() {});
          },
        ),
      ],
    );
  }
}
