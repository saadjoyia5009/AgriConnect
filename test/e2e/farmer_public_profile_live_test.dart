// Opt-in only. Start via tool/verify_farmer_public_profile.py.
// Real HTTP + real Django/PostgreSQL; platform preferences/secure storage and
// widget font assets are emulated. No API responses/providers are mocked.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:agriconnect/app.dart';
import 'package:agriconnect/config/api_config.dart';
import 'package:agriconnect/providers/farmer_public_provider.dart';
import 'package:agriconnect/screens/buyer/buyer_crop_detail_screen.dart';
import 'package:agriconnect/screens/buyer/buyer_dashboard_screen.dart';
import 'package:agriconnect/screens/farmers/farmer_public_profile_screen.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/auth_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:agriconnect/utils/token_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const fixturePath = String.fromEnvironment('FARMER_E2E_FIXTURE');

class _RealHttpOverrides extends HttpOverrides {}

class _LocalTransport extends http.BaseClient {
  _LocalTransport(this.base, this.network);
  final Uri base;
  final http.Client network;
  final requests = <({String path, String? page, int status})>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final app = Uri.parse(ApiConfig.baseUrl);
    if (request.url.origin != app.origin ||
        !request.url.path.startsWith('${app.path}/')) {
      throw StateError('E2E refuses requests outside the application API');
    }
    final target = base.replace(
      path: request.url.path,
      query: request.url.query,
    );
    final local = http.Request(request.method, target)
      ..headers.addAll(request.headers)
      ..bodyBytes = await request.finalize().toBytes()
      ..followRedirects = false
      ..persistentConnection = false;
    final result = await network.send(local);
    requests.add((
      path: request.url.path,
      page: request.url.queryParameters['page'],
      status: result.statusCode,
    ));
    return result;
  }

  @override
  void close() => network.close();
}

// Let real sockets and Flutter's fake clock progress together. A pure
// pumpAndSettle cannot complete while real HTTP-backed loading indicators run.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void _installTestFonts(String path) {
  // Use the SDK's standard widget-test font, with no external font downloads.
  // This verifies localization/navigation, not font rendering or visual fidelity.
  final assets = Directory('build/unit_test_assets');
  const codec = StandardMessageCodec();
  final original = File('${assets.path}/AssetManifest.bin').readAsBytesSync();
  final manifest = Map<Object?, Object?>.from(
    codec.decodeMessage(ByteData.sublistView(original)) as Map,
  );
  final font = ByteData.sublistView(File(path).readAsBytesSync());
  final names = [
    'Thin',
    'ExtraLight',
    'Light',
    'Regular',
    'Medium',
    'SemiBold',
    'Bold',
    'ExtraBold',
    'Black',
  ];
  final fonts = names.map((name) => 'e2e-fonts/Outfit-$name.ttf').toSet();
  for (final key in fonts) {
    manifest[key] = [
      {'asset': key},
    ];
  }
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMessageHandler('flutter/assets', (message) async {
        final key = utf8.decode(
          message!.buffer.asUint8List(
            message.offsetInBytes,
            message.lengthInBytes,
          ),
        );
        if (key == 'AssetManifest.bin') return codec.encodeMessage(manifest);
        if (fonts.contains(key)) return font;
        final file = File('${assets.path}/$key');
        return file.existsSync()
            ? ByteData.sublistView(file.readAsBytesSync())
            : null;
      });
  addTearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', null),
  );
}

Future<void> _until(WidgetTester tester, bool Function() ready) async {
  final elapsed = Stopwatch()..start();
  while (!ready()) {
    if (elapsed.elapsed > const Duration(seconds: 30)) {
      throw TestFailure('Timed out waiting for local Django UI state');
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  await _settle(tester);
}

Future<void> _back(WidgetTester tester) async {
  final context = tester.element(find.byType(Scaffold).last);
  await tester.tap(
    find.byTooltip(MaterialLocalizations.of(context).backButtonTooltip),
  );
  await _settle(tester);
}

Future<void> _tap(
  WidgetTester tester,
  Finder target, {
  bool profile = false,
}) async {
  if (profile) {
    final scroll = find
        .descendant(
          of: find.byType(FarmerPublicProfileScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    tester.state<ScrollableState>(scroll).position.jumpTo(0);
    await tester.pump();
    await tester.scrollUntilVisible(
      target,
      450,
      scrollable: scroll,
      maxScrolls: 60,
    );
  } else {
    await tester.ensureVisible(target);
  }
  await _settle(tester);
  await tester.tap(target);
  await tester.pump();
}

FarmerPublicProvider _state(WidgetTester tester) => tester
    .element(find.byType(FarmerPublicProfileScreen))
    .read<FarmerPublicProvider>();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final language in ['en', 'ur']) {
    testWidgets(
      'real Django public farmer flow ($language)',
      (tester) async {
        final fixture =
            jsonDecode(File(fixturePath).readAsStringSync())
                as Map<String, dynamic>;
        _installTestFonts(fixture['test_font'] as String);
        final base = Uri.parse(fixture['base_url'] as String);
        if (base.scheme != 'http' ||
            base.host != '127.0.0.1' ||
            base.port < 1024 ||
            base.userInfo.isNotEmpty ||
            base.hasQuery ||
            base.path.isNotEmpty ||
            base.hasFragment) {
          throw StateError(
            'E2E accepts only an explicit localhost test server',
          );
        }
        final network = IOClient(
          HttpOverrides.runWithHttpOverrides(
            HttpClient.new,
            _RealHttpOverrides(),
          ),
        );
        final marker = await tester.runAsync(
          () => network.get(base.resolve('/__isolated__/')),
        );
        if (marker?.statusCode != 200 ||
            (jsonDecode(marker!.body) as Map)['isolated_marker'] !=
                fixture['isolated_marker']) {
          network.close();
          throw StateError('Local server did not prove fixture isolation');
        }
        final original = ApiService.client;
        final transport = _LocalTransport(base, network);
        ApiService.client = (await tester.runAsync(
          () async => SessionClient(transport),
        ))!;
        addTearDown(() {
          ApiService.client.close();
          ApiService.client = original;
        });
        FlutterSecureStorage.setMockInitialValues({});
        SharedPreferences.setMockInitialValues({
          'buyer_language_code': language,
        });
        tester.view.physicalSize = const Size(800, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pump();
        final auth = AuthService();
        debugPrint('E2E: isolated login');
        final login = await tester.runAsync(
          () => auth.login(
            email: fixture['email'] as String,
            password: fixture['password'] as String,
          ),
        );
        debugPrint('E2E: login response received');
        expect(login?.success, isTrue);
        expect(login?.role, 'buyer');
        final stored = await tester.runAsync(
          () async =>
              await TokenStorage.getAccessToken() != null &&
              await TokenStorage.getRefreshToken() != null,
        );
        expect(stored, isTrue);
        debugPrint('E2E: starting application');
        await tester.pumpWidget(const AgriConnectApp());
        await _until(
          tester,
          () => find.text('E2E Listing 22').evaluate().isNotEmpty,
        );
        expect(find.byType(BuyerDashboardScreen), findsOneWidget);
        await _tap(tester, find.text('E2E Listing 22'));
        await _until(
          tester,
          () => find.byType(BuyerCropDetailScreen).evaluate().isNotEmpty,
        );
        await _tap(tester, find.byKey(const ValueKey('open-public-farmer')));
        await _until(
          tester,
          () =>
              find.byType(FarmerPublicProfileScreen).evaluate().isNotEmpty &&
              _state(tester).cropsLoaded &&
              _state(tester).reviews.hasLoaded,
        );
        final provider = _state(tester);
        expect(provider.error, isNull);
        expect(provider.profile!.id, fixture['farmer_id']);
        expect(provider.profile!.id != fixture['farmer_profile_id'], isTrue);
        expect(provider.profile!.displayName, 'E2E Ayesha Khan');
        expect(provider.profile!.location, 'Multan');
        expect(provider.profile!.memberSince.year, 2020);
        expect(provider.profile!.activeListingsCount, 22);
        expect(provider.profile!.completedOrdersCount, 23);
        expect(provider.profile!.ratingSummary.count, 21);
        expect(
          provider.profile!.ratingSummary.average,
          closeTo(103 / 21, 0.000001),
        );
        expect(provider.crops.length, 20);
        expect(provider.reviews.reviews.length, 20);
        expect(
          Directionality.of(
            tester.element(find.byType(FarmerPublicProfileScreen)),
          ),
          language == 'ur' ? TextDirection.rtl : TextDirection.ltr,
        );

        await _tap(
          tester,
          find.text(
            language == 'ur' ? 'مزید فصلیں دکھائیں' : 'Load more crops',
          ),
          profile: true,
        );
        await _until(
          tester,
          () => !provider.cropsLoading && provider.crops.length == 22,
        );
        expect(provider.hasMoreCrops, isFalse);
        expect(
          provider.crops.every(
            (crop) =>
                crop.status == 'active' && double.parse(crop.quantity) > 0,
          ),
          isTrue,
        );
        expect(
          provider.crops.any(
            (crop) =>
                crop.name.contains('Draft') || crop.name.contains('Sold out'),
          ),
          isFalse,
        );
        expect(
          transport.requests.any(
            (r) =>
                r.path.endsWith('/crops/') && r.page == '2' && r.status == 200,
          ),
          isTrue,
        );

        // Navigate a real crop from page two, then confirm the profile reloads.
        await _tap(
          tester,
          find.byKey(ValueKey('farmer-crop-${fixture['last_crop_id']}')),
          profile: true,
        );
        await _until(
          tester,
          () => find.byType(BuyerCropDetailScreen).evaluate().isNotEmpty,
        );
        await _back(tester);
        await _until(
          tester,
          () =>
              find.byType(FarmerPublicProfileScreen).evaluate().isNotEmpty &&
              _state(tester).cropsLoaded &&
              !_state(tester).cropsLoading,
        );
        await _tap(
          tester,
          find.byKey(const ValueKey('public-farmer-reviews')),
          profile: true,
        );
        await _until(
          tester,
          () => find.text('E2E visible review 21').evaluate().isNotEmpty,
        );
        expect(find.text('E2E farmer reply'), findsWidgets);
        await _tap(
          tester,
          find.text(language == 'ur' ? 'مزید دیکھیں' : 'Load more'),
          profile: true,
        );
        await _until(
          tester,
          () =>
              !provider.reviews.isLoading &&
              provider.reviews.reviews.length == 21,
        );
        expect(provider.reviews.hasMore, isFalse);
        expect(
          provider.reviews.reviews.every((review) => !review.isHidden),
          isTrue,
        );
        expect(
          provider.reviews.reviews.any(
            (review) => review.comment.contains('hidden'),
          ),
          isFalse,
        );
        expect(
          transport.requests.any(
            (r) =>
                r.path.endsWith('/reviews/') &&
                r.page == '2' &&
                r.status == 200,
          ),
          isTrue,
        );
        expect(
          transport.requests.any((r) => r.path == '/api/profile/'),
          isFalse,
        );

        // Reopen the real app using persisted test-platform tokens and real /session/.
        await tester.pumpWidget(const SizedBox.shrink());
        await _settle(tester);
        debugPrint('E2E: starting application');
        await tester.pumpWidget(const AgriConnectApp());
        await _until(
          tester,
          () => find.text('E2E Listing 22').evaluate().isNotEmpty,
        );
        await _tap(tester, find.text('E2E Listing 22'));
        await _until(
          tester,
          () => find.byType(BuyerCropDetailScreen).evaluate().isNotEmpty,
        );
        await _tap(tester, find.byKey(const ValueKey('open-public-farmer')));
        await _until(
          tester,
          () =>
              find.byType(FarmerPublicProfileScreen).evaluate().isNotEmpty &&
              _state(tester).profile != null &&
              _state(tester).reviews.hasLoaded,
        );
        expect(_state(tester).profile!.ratingSummary.count, 21);
        await _back(tester);
        await _settle(tester);
        await _back(tester);
        await _settle(tester);

        // A suspended target yields the actual backend 404, with no child reads.
        final before = transport.requests.length;
        unawaited(
          openFarmerPublicProfile(
            tester.element(find.byType(BuyerDashboardScreen)),
            fixture['suspended_farmer_id'] as int,
          ),
        );
        await _until(
          tester,
          () => find
              .text(
                language == 'ur'
                    ? 'اس کسان کا پروفائل دستیاب نہیں ہے۔'
                    : 'This farmer profile is unavailable.',
              )
              .evaluate()
              .isNotEmpty,
        );
        final suspendedReads = transport.requests
            .skip(before)
            .where((r) => r.path.contains('/farmers/'))
            .toList();
        expect(suspendedReads.length, 1);
        expect(suspendedReads.single.status, 404);
        await _back(tester);
        await _settle(tester);
        unawaited(
          openFarmerPublicProfile(
            tester.element(find.byType(BuyerDashboardScreen)),
            fixture['empty_farmer_id'] as int,
          ),
        );
        await _until(
          tester,
          () =>
              find.byType(FarmerPublicProfileScreen).evaluate().isNotEmpty &&
              _state(tester).cropsLoaded &&
              _state(tester).reviews.hasLoaded,
        );
        expect(_state(tester).profile!.location, isNull);
        expect(_state(tester).profile!.ratingSummary.average, isNull);
        expect(_state(tester).crops, isEmpty);
        expect(_state(tester).reviews.reviews, isEmpty);
        expect(
          find.text(
            language == 'ur'
                ? 'مقام فراہم نہیں کیا گیا'
                : 'Location not shared',
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            language == 'ur'
                ? 'کوئی فصل دستیاب نہیں ہے۔'
                : 'No active crops available.',
          ),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await _settle(tester);
        expect(await tester.runAsync(auth.logout), isTrue);
        expect(
          await tester.runAsync(
            () async => await TokenStorage.getAccessToken() == null,
          ),
          isTrue,
        );
        network.close();
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
      skip: fixturePath.isEmpty,
      timeout: const Timeout(Duration(minutes: 3)),
    );
  }
}
