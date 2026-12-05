import 'package:suwa_maga/core/contracts/contracts.dart';

import '../emergency/harness.dart';

const disclosure =
    'Suwa Maga is an AI assistant. It has not named an illness and it is not '
    'a diagnosis.';
const disclosureWithCauses =
    'Suwa Maga is an AI assistant, not a doctor. The possible causes are not '
    'a diagnosis.';
const prototypeNotice =
    'This is a test version. A doctor has not checked this advice yet.';
const disclaimer =
    'These are possibilities a doctor may check for. This is not a diagnosis. '
    'Only a doctor can tell what is causing this.';

/// An outcome card like the design's "Get seen today" card.
OutcomeCard outcomeCard({
  UrgencyBand band = UrgencyBand.seeDoctorToday,
  String service = 'opd',
  List<Facility>? facilities,
  LocalizedText? likelyTest,
  bool noLikelyTest = false,
  List<LocalizedText>? warningSigns,
  List<SummaryLine>? summary,
  List<LocalizedText> possibleCauses = const [],
  bool notCovered = false,
}) => OutcomeCard(
  band: band,
  service: service,
  facilities:
      facilities ??
      [
        facility(
          'opd_1',
          synthetic: true,
          mapsUrl: 'https://maps.example.invalid/opd_1',
        ),
      ],
  likelyTest: noLikelyTest ? null : (likelyTest ?? text('A full blood count')),
  warningSigns:
      warningSigns ??
      [text('Your gums start bleeding'), text('You feel drowsy')],
  summary:
      summary ??
      [
        SummaryLine(question: text('How long'), answer: text('3 to 5 days')),
        SummaryLine(question: text('Rash'), answer: text('No')),
      ],
  possibleCauses: possibleCauses,
  notCovered: notCovered,
);

final causeA = text('Cause A');
final causeB = text('Cause B');
final causeC = text('Cause C');
final causeD = text('Cause D');
