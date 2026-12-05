import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suwa_maga/features/emergency/url_opener.dart';
import 'package:url_launcher/url_launcher.dart';

import 'harness.dart';

void main() {
  test('the real opener hands the URL to another app', () async {
    final calls = <(Uri, LaunchMode)>[];
    // A stand-in for url_launcher's launchUrl, so nothing is dialled.
    Future<bool> launch(
      Uri url, {
      LaunchMode mode = LaunchMode.platformDefault,
    }) async {
      calls.add((url, mode));
      return true;
    }

    final opened = await UrlLauncherOpener(launch: launch)
        .open(Uri.parse('tel:1990'));

    expect(opened, isTrue);
    expect(calls, [(Uri.parse('tel:1990'), LaunchMode.externalApplication)]);
  });

  testWidgets('screens use the real opener unless a scope gives another', (
    tester,
  ) async {
    late UrlOpener outside;
    late UrlOpener inside;
    final fake = FakeUrlOpener();
    await tester.pumpWidget(
      Column(
        children: [
          Builder(
            builder: (context) {
              outside = UrlOpenerScope.of(context);
              return const SizedBox();
            },
          ),
          UrlOpenerScope(
            opener: fake,
            child: Builder(
              builder: (context) {
                inside = UrlOpenerScope.of(context);
                return const SizedBox();
              },
            ),
          ),
        ],
      ),
    );

    expect(outside, isA<UrlLauncherOpener>());
    expect(inside, same(fake));
  });
}
