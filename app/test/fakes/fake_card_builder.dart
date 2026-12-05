import 'package:suwa_maga/core/contracts/contracts.dart';

/// Returns cards made from the [EngineOutcome] it is given, with no
/// facilities unless [facilities] is set.
class FakeCardBuilder implements CardBuilder {
  FakeCardBuilder({this.facilities = const []});

  final List<Facility> facilities;
  int outcomeCalls = 0;
  int notCoveredCalls = 0;
  final List<RedFlagRule?> emergencyRules = [];

  @override
  OutcomeCard outcome({
    required Presentation presentation,
    required EngineOutcome result,
    required Map<String, String> answers,
  }) {
    outcomeCalls++;
    return OutcomeCard(
      band: result.band,
      service: result.service,
      facilities: facilities,
      likelyTest: result.likelyTest,
      warningSigns: result.warningSigns,
      summary: const [],
      capped: result.capped,
    );
  }

  @override
  OutcomeCard notCovered({
    Presentation? presentation,
    Map<String, String> answers = const {},
  }) {
    notCoveredCalls++;
    return OutcomeCard(
      band: UrgencyBand.seeDoctorSoon,
      service: 'opd',
      facilities: facilities,
      warningSigns: const [
        LocalizedText(en: 'Warning', si: 'Warning', ta: 'Warning'),
      ],
      summary: const [],
      notCovered: true,
    );
  }

  @override
  EmergencyCard emergency(RedFlagRule? rule) {
    emergencyRules.add(rule);
    return EmergencyCard(reason: rule?.reason, facilities: facilities);
  }
}
