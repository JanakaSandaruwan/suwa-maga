import 'package:suwa_maga/core/contracts/contracts.dart';

/// Returns `steps[n]` after `n` question screens (the last step once past the
/// end), so it stays a function of its input like the real engine (T4).
class FakeDifferentialEngine implements DifferentialEngine {
  FakeDifferentialEngine(this.steps) : assert(steps.isNotEmpty);

  final List<EngineStep> steps;
  final List<EngineInput> inputs = [];

  @override
  EngineStep next(EngineInput input) {
    inputs.add(input);
    final i = input.questionsShown;
    return steps[i < steps.length ? i : steps.length - 1];
  }
}
