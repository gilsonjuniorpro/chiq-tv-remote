import 'package:chiq_tv_remote/data/repositories/tv_remote_repository.dart';
import 'package:chiq_tv_remote/data/services/mdns_discovery_service.dart';
import 'package:chiq_tv_remote/domain/models/tv_device.dart';
import 'package:chiq_tv_remote/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeDiscoveryService extends MdnsDiscoveryService {
  const _FakeDiscoveryService();

  @override
  Future<List<TvDevice>> discover({
    Duration timeout = const Duration(seconds: 4),
  }) async {
    return const [
      TvDevice(
        id: '192.168.1.42',
        name: 'CHiQ L32G5NW',
        host: '192.168.1.42',
      ),
    ];
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('renders CHiQ L32G5NW remote layout and connects via Demo TV',
      (WidgetTester tester) async {
    final repo = TvRemoteRepository(
      discoveryService: const _FakeDiscoveryService(),
    );
    addTearDown(repo.dispose);

    await tester.pumpWidget(ChiqTvRemoteApp(repository: repo));
    await tester.pumpAndSettle();

    // Verify TV model branding extracted from user's photos
    expect(find.text('CHiQ L32G5NW'), findsOneWidget);
    expect(find.text('NETFLIX'), findsOneWidget);
    expect(find.text('YouTube'), findsOneWidget);
    expect(find.text('prime video'), findsOneWidget);
    expect(find.text('Google Play'), findsOneWidget);
    expect(find.byKey(const Key('remote_power')), findsOneWidget);
    expect(find.byKey(const Key('remote_dpad_ok')), findsOneWidget);

    // Open device connection sheet -> discovers simulated CHiQ TV & lets us pick Demo TV
    await tester.tap(find.byKey(const Key('connection_status_pill')));
    await tester.pumpAndSettle();

    expect(find.text('192.168.1.42 · Tap Pair'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('demo_instant_button')));
    await tester.tap(find.byKey(const Key('demo_instant_button')));
    await tester.pumpAndSettle();

    // Connected to Demo CHiQ L32G5NW at initial VOL 24
    expect(find.text('VOL 24'), findsOneWidget);
    expect(find.text('DEMO'), findsOneWidget);

    // Tap Volume Up -> updates live volume from 24 to 26
    await tester.ensureVisible(find.byKey(const Key('remote_vol_up')));
    await tester.tap(find.byKey(const Key('remote_vol_up')));
    await tester.pumpAndSettle();

    expect(find.text('VOL 26'), findsOneWidget);

    // Launch Netflix shortcut
    await tester.ensureVisible(find.byKey(const Key('remote_app_netflix')));
    await tester.tap(find.byKey(const Key('remote_app_netflix')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Netflix'), findsWidgets);

    // Switch to Touchpad tab & send keyboard text
    await tester.tap(find.text('Touchpad'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('tv_keyboard_input')),
      'Planet Earth',
    );
    await tester.tap(find.byKey(const Key('tv_keyboard_send')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Planet Earth'), findsOneWidget);

    // Switch to CHiQ TV Info tab & confirm specs from photos
    await tester.tap(find.text('CHiQ TV'));
    await tester.pumpAndSettle();

    expect(find.text('L32G5NW'), findsOneWidget);
    expect(find.text('GZB2H3H3CZE0000511'), findsOneWidget);
    expect(find.text('Dolby Audio'), findsOneWidget);
  });

  testWidgets('completes 6-character PIN pairing flow in Demo PIN mode',
      (WidgetTester tester) async {
    final repo = TvRemoteRepository(
      discoveryService: const _FakeDiscoveryService(),
    );
    addTearDown(repo.dispose);

    await tester.pumpWidget(ChiqTvRemoteApp(repository: repo));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('connection_status_pill')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('demo_pair_button')));
    await tester.tap(find.byKey(const Key('demo_pair_button')));
    await tester.pumpAndSettle();

    // Pairing dialog appears with the Demo TV's 6-char hex PIN
    expect(find.byKey(const Key('pairing_pin_field')), findsOneWidget);
    final demoPin = repo.currentState.demoPairingPin!;
    expect(demoPin.length, 6);

    await tester.enterText(find.byKey(const Key('pairing_pin_field')), demoPin);
    await tester.tap(find.byKey(const Key('pairing_pin_submit')));
    await tester.pumpAndSettle();

    expect(repo.currentState.isConnected, isTrue);
    expect(find.text('VOL 24'), findsOneWidget);
  });
}
