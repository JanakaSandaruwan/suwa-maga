import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/contracts/contracts.dart';
import '../../l10n/gen/app_localizations.dart';
import '../assessment/assessment_layout.dart' show AiNotice;
import '../emergency/card_parts.dart';
import '../directory/nearest.dart';
import 'ai_warning_signs.dart';
import 'doctor_summary_screen.dart';
import 'possible_causes_line.dart';
import 'prototype_notice.dart';
import 'urgency_banner.dart';

/// "What to do next": the outcome card, in the order a worried reader needs
/// it (D2): how urgent, where to go, what to bring, the likely test, when to
/// worry. Then the possible-causes line if the card carries one (D9), the
/// summary for the doctor (D7), and the card's notes: the prototype notice
/// (D10), except on an emergency-band card, and the AI disclosure.
///
/// Every word is an app string or reviewed text from the card; facility
/// details come from directory rows (D3, D5). Nothing here calls a model.
///
/// The one exception (#161) is a card that is [OutcomeCard.aiWritten]: after
/// the reviewed warning signs it says that AI wrote the questions, then
/// offers the warning signs Gemini wrote behind a tap of their own, and the
/// possible-causes line says AI wrote its names. The urgency, where to go
/// and the reviewed warning signs above them are as on any other card.
class OutcomeScreen extends StatelessWidget {
  const OutcomeScreen({super.key, this.card, this.notes});

  /// The card to show. When null, the card the route was opened with (see
  /// [open]).
  final OutcomeCard? card;

  /// For the summary for the doctor: the main problem, the patient's age and
  /// sex (#208) and the confirmed test values (#205). When null, those
  /// [open] stored for the card shown.
  final DoctorNotes? notes;

  /// Shows [card], from [CardBuilder.outcome] or [CardBuilder.notCovered].
  /// It replaces the interview, so the card ends with its own way home.
  /// [notes] are shown on the summary for the doctor, and nowhere else.
  static void open(
    BuildContext context,
    OutcomeCard card, {
    DoctorNotes notes = const DoctorNotes(),
  }) {
    _notesOf[card] = notes;
    context.go(Routes.outcome, extra: card);
  }

  /// The notes [open] was given for each card. They go with the card object
  /// rather than in the route's extra, so the extra stays the card alone and
  /// whatever reads the shown card from the route still finds it there.
  static final _notesOf = Expando<DoctorNotes>('doctor notes');

  @override
  Widget build(BuildContext context) {
    final shown = card ?? routeExtra<OutcomeCard>(context);
    final values =
        (card != null ? notes : null) ??
        (shown == null ? null : _notesOf[shown]) ??
        const DoctorNotes();
    return AppShell(
      // A card in the emergency band gets the full-width 1990 bar, as the
      // emergency card does.
      callButton: shown?.band == UrgencyBand.emergency
          ? CallButtonStyle.full
          : CallButtonStyle.pill,
      body: shown == null ? const _NoCard() : _Card(shown, notes: values),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card(this.card, {required this.notes});

  final OutcomeCard card;
  final DoctorNotes notes;

  /// The service's name, e.g. "Outpatient department (OPD)" (D4).
  static String serviceLabel(AppLocalizations l10n, String service) =>
      switch (service) {
        'opd' => l10n.outcome_service_opd,
        'etu' => l10n.outcome_service_etu,
        _ => l10n.outcome_service_other,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = cardLanguage(context);
    final text = Theme.of(context).textTheme;
    final likelyTest = card.likelyTest;
    final causes = possibleCausesToShow(card);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          UrgencyBanner(card.band),
          if (card.notCovered) ...[
            const SizedBox(height: 12),
            Text(l10n.outcome_not_covered, style: text.bodyLarge),
          ],
          const SizedBox(height: 14),
          // #215: the nearest place first once the phone's position is known.
          NearestPlaces(
            places: card.facilities,
            builder: (context, places, here) {
              final place = places.firstOrNull;
              return CardBox(
                children: [
                  SectionLabel(l10n.outcome_where_to_go),
                  const SizedBox(height: 4),
                  Text(serviceLabel(l10n, card.service), style: text.bodyLarge),
                  if (place != null) ...[
                    const SizedBox(height: 8),
                    FacilityDetails(place, km: kmFrom(here, place)),
                    const NearestButton(),
                  ],
                  if (card.facilities.length > 1)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        onPressed: () => context.push(Routes.directory),
                        child: Text(l10n.outcome_other_places),
                      ),
                    ),
                  if (place != null) ...[
                    const Divider(height: 24),
                    SectionLabel(l10n.outcome_bring),
                    const SizedBox(height: 4),
                    Text(place.bring.of(language), style: text.bodyLarge),
                  ],
                  if (likelyTest != null) ...[
                    const Divider(height: 24),
                    SectionLabel(l10n.outcome_likely_test),
                    const SizedBox(height: 4),
                    Text(
                      likelyTest.of(language),
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          _WarningSigns(card.warningSigns),
          // #161: everything above is reviewed content. From here to the
          // buttons, what Gemini wrote, each part saying so. Never on a card
          // in the emergency band, which shows none of it.
          if (card.aiWritten && card.band != UrgencyBand.emergency) ...[
            const SizedBox(height: 16),
            AiNotice(
              text: causes.isEmpty
                  ? l10n.outcome_ai_notice
                  : l10n.outcome_ai_notice_possible_causes,
            ),
            if (card.aiWarningSigns.isNotEmpty) ...[
              const SizedBox(height: 12),
              AiWarningSigns(signs: card.aiWarningSigns),
            ],
          ],
          if (causes.isNotEmpty) ...[
            const SizedBox(height: 16),
            PossibleCausesLine(causes: causes, aiWritten: card.aiWritten),
          ],
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DoctorSummaryScreen(
                  summary: card.summary,
                  aiWritten: card.aiWritten,
                  notes: notes,
                ),
              ),
            ),
            icon: const Icon(Icons.description_outlined),
            label: Text(l10n.outcome_show_doctor),
          ),
          const SizedBox(height: 12),
          // The card replaced the interview, so there is nothing to go back
          // to: this is the way home (D1).
          OutlinedButton(
            onPressed: () => context.go(Routes.home),
            child: Text(l10n.outcome_back_to_start),
          ),
          // After the urgency and the actions (D2, D10). An emergency-band
          // card leaves it out, as the emergency card does, so nothing casts
          // doubt on "go now"; every other card, not-covered too, has it.
          if (card.band != UrgencyBand.emergency) ...[
            const SizedBox(height: 16),
            PrototypeNotice(l10n.outcome_prototype_notice),
          ],
          const SizedBox(height: 12),
          // #161: a card that holds words AI wrote (warning signs behind
          // their tap, question labels in the summary, perhaps names) never
          // ends by saying that no illness was named: nothing checks that
          // for those words. It has a closing line of its own, with or
          // without the possible-causes line.
          Text(
            card.aiWritten
                ? l10n.outcome_ai_disclosure_ai_written
                : causes.isEmpty
                ? l10n.outcome_ai_disclosure
                : l10n.outcome_ai_disclosure_possible_causes,
            style: text.bodySmall?.copyWith(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

/// "Go to the emergency unit now if", with a warning triangle (D6, Q8).
class _WarningSigns extends StatelessWidget {
  const _WarningSigns(this.signs);

  final List<LocalizedText> signs;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = cardLanguage(context);
    final heading = Theme.of(context).textTheme.titleSmall
        ?.copyWith(color: AppColors.emergencyDark, fontWeight: FontWeight.w700);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              size: 20,
              color: AppColors.emergencyDark,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(l10n.outcome_warning_signs, style: heading),
              ),
            ),
          ],
        ),
        for (final sign in signs) Bullet(sign.of(language)),
      ],
    );
  }
}

/// Opened without a card: say so and offer the way back (D1).
class _NoCard extends StatelessWidget {
  const _NoCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.outcome_no_card,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => context.go(Routes.home),
            child: Text(l10n.outcome_start_again),
          ),
        ],
      ),
    );
  }
}
