import 'package:material_ui/material_ui.dart';

import '../../app/placeholder_screen.dart';
import '../../app/routes.dart';
import '../../app/shell.dart';
import '../../app/theme.dart';
import '../../core/contracts/contracts.dart';
import '../../l10n/gen/app_localizations.dart';
import '../directory/bundled_content.dart';
import '../emergency/card_parts.dart';
import '../outcome/prototype_notice.dart';

/// Health tips (H1–H3): a choice of topics, then the chosen topic's tips in
/// file order. Each tip shows its title, summary, source and published date;
/// a tip with a body opens to show it.
///
/// Every word of a tip comes from the content bundle (H3); only the labels
/// around it are app strings. Read from the bundle in the app, so it works
/// with no network (Q3). The full-width 1990 button is above it (E1).
class TipsScreen extends StatelessWidget {
  const TipsScreen({super.key, this.content});

  /// The bundle to show; when null, the one shipped in the app.
  final ContentBundle? content;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BundledContent(
      content: content,
      builder: (context, content) =>
          AppShell(callButton: CallButtonStyle.full, body: _Tips(content)),
      loading: const AppShell(
        callButton: CallButtonStyle.full,
        body: SizedBox.shrink(),
      ),
      // With no bundle the screen stays on its T02 placeholder, as home
      // stays on its T17 one with no flow.
      missing: PlaceholderScreen(
        title: l10n.tips_title,
        task: 'T16',
        links: const {'Home': Routes.home},
        callButton: CallButtonStyle.full,
      ),
    );
  }
}

class _Tips extends StatefulWidget {
  const _Tips(this.content);

  final ContentBundle content;

  @override
  State<_Tips> createState() => _TipsState();
}

class _TipsState extends State<_Tips> {
  /// The topic the patient chose; until then, the first.
  String? _chosen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = cardLanguage(context);
    final text = Theme.of(context).textTheme;
    final tips = widget.content.tips;
    // A topic with no tips would open on nothing, so it is not offered.
    final topics = [
      for (final topic in widget.content.tipTopics)
        if (tips.any((tip) => tip.topic == topic.id)) topic,
    ];
    final shown =
        topics.where((topic) => topic.id == _chosen).firstOrNull ??
        topics.firstOrNull;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.tips_title,
              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final topic in topics)
                _TopicButton(
                  label: topic.label.of(language),
                  selected: topic == shown,
                  onPressed: () => setState(() => _chosen = topic.id),
                ),
            ],
          ),
          for (final tip in tips)
            if (tip.topic == shown?.id) ...[
              const SizedBox(height: 12),
              _TipCard(tip, key: ValueKey(tip.id)),
            ],
          const SizedBox(height: 20),
          PrototypeNotice(l10n.tips_prototype_notice), // D10
          const SizedBox(height: 12),
          Text(
            l10n.tips_source_note,
            style: text.bodySmall?.copyWith(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

/// A topic to choose, as in the design's row of pills. Unlike a chip, a long
/// label wraps rather than being cut off. The chosen one is filled and
/// carries a tick, so it is not told by colour alone (Q8).
class _TopicButton extends StatelessWidget {
  const _TopicButton({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(minTapTarget, minTapTarget),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            backgroundColor: selected ? AppColors.primary : AppColors.card,
            foregroundColor: selected ? Colors.white : AppColors.ink,
            side: BorderSide(
              color: selected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                const Icon(Icons.check, size: 18),
                const SizedBox(width: 6),
              ],
              Flexible(child: Text(label)),
            ],
          ),
        ),
      ),
    );
  }
}

/// One tip: title, summary, then its source and published date (H2). A tip
/// with a body opens to show it.
class _TipCard extends StatelessWidget {
  const _TipCard(this.tip, {super.key});

  final Tip tip;

  static final _shape = RoundedRectangleBorder(
    side: const BorderSide(color: AppColors.border),
    borderRadius: BorderRadius.circular(cardRadius),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = cardLanguage(context);
    final text = Theme.of(context).textTheme;
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tip.title.of(language),
          style: text.titleMedium?.copyWith(
            color: AppColors.ink,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          tip.summary.of(language),
          style: text.bodyMedium?.copyWith(color: AppColors.ink),
        ),
        const SizedBox(height: 6),
        Text(
          [
            l10n.tips_source(tip.source.of(language)),
            l10n.tips_published(tip.published),
          ].join(' · '),
          style: text.bodySmall?.copyWith(color: AppColors.muted),
        ),
      ],
    );

    final body = tip.body;
    if (body == null) return CardBox(children: [heading]);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(cardRadius),
        boxShadow: cardShadow,
      ),
      child: Material(
        color: AppColors.card,
        shape: _shape,
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: AppColors.ink,
          collapsedIconColor: AppColors.ink,
          tilePadding: const EdgeInsetsDirectional.fromSTEB(16, 8, 12, 8),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          title: heading,
          children: [Text(body.of(language), style: text.bodyLarge)],
        ),
      ),
    );
  }
}
