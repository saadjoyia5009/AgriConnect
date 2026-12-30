import 'dart:async';
import 'dart:io';

import 'package:agriconnect/config/app_config.dart';
import 'package:agriconnect/models/crop_model.dart';
import 'package:agriconnect/providers/buyer_favorite_provider.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/screens/buyer/buyer_crop_detail_screen.dart';
import 'package:agriconnect/services/crop_share_service.dart';
import 'package:agriconnect/utils/crop_share_text.dart';
import 'package:agriconnect/widgets/crop_share_button.dart';
import 'package:agriconnect/widgets/my_crops/my_crop_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

CropModel listing() => CropModel.fromJson({
  'id': 'internal-crop-id',
  'farmer': 'internal-farmer-id',
  'name': 'Wheat',
  'farmer_name': 'Ayesha Khan',
  'image': 'https://images.example.invalid/secret-image.jpg',
  'price_per_unit': '2500.50',
  'quantity': '10.25',
  'unit': 'per 40 kg',
  'farm_location': 'Multan',
  'estimated_harvest_date': '2026-12-29',
  'status': 'active',
  'category': 'grains',
  'description': 'Private note: secret@example.invalid, +923001234567',
  'phone': '+923009876543',
  'email': 'farmer@example.invalid',
  'address': 'House 42, Secret Road',
  'access_token': 'never-share-token',
});

const origin = Rect.fromLTWH(10, 20, 48, 48);
const dismissed = ShareResult('', ShareResultStatus.dismissed);
const channel = MethodChannel('dev.fluttercommunity.plus/share');

class QuietFavorites extends BuyerFavoriteProvider {
  @override
  Future<void> fetchFavorites() async {}
}

Widget host(Widget child, {bool urdu = false}) => MultiProvider(
  providers: [
    ChangeNotifierProvider(
      create: (_) =>
          LanguageProvider(initialLocale: Locale(urdu ? 'ur' : 'en')),
    ),
    ChangeNotifierProvider<BuyerFavoriteProvider>(
      create: (_) => QuietFavorites(),
    ),
  ],
  child: MaterialApp(home: Scaffold(body: child)),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final english = LanguageProvider();
  final urdu = LanguageProvider(initialLocale: const Locale('ur'));

  test('English message uses public fields, unit and calendar date', () {
    expect(
      buildCropShareText(
        listing(),
        english,
        appLink: 'https://example.invalid/app',
      ),
      'Wheat\nPrice: Rs. 2500.50 per 40 Kg\nAvailable quantity: 10.25 × 40 Kg\n'
      'City: Multan\nHarvest Date: 29/12/2026\nFarmer: Ayesha Khan\n'
      'AgriConnect app: https://example.invalid/app',
    );
  });

  test('Urdu labels and compound units follow the current language', () {
    expect(
      buildCropShareText(
        listing(),
        urdu,
        appLink: 'https://example.invalid/app',
      ),
      'Wheat\nقیمت: روپے 2500.50 فی 40 کلو\nدستیاب مقدار: 10.25 × 40 کلو\n'
      'شہر: Multan\nکٹائی کی تاریخ: 29/12/2026\nکسان: Ayesha Khan\n'
      'ایگری کنیکٹ ایپ: https://example.invalid/app',
    );
    expect(
      buildCropShareText(listing().copyWith(unit: 'kg'), urdu),
      contains('10.25 کلو'),
    );
  });

  test('missing/invalid harvest and empty link lines are omitted', () {
    expect(AppConfig.shareLink, isEmpty);
    for (final date in ['', 'dd/mm/yyyy', '2026-02-30']) {
      final text = buildCropShareText(
        listing().copyWith(harvestDate: date),
        english,
      );
      expect(text, isNot(contains('Harvest')));
      expect(text, isNot(contains('AgriConnect app:')));
      expect(text, isNot(contains('http')));
    }
  });

  test('no private fields, free-form address, email/phone farmer fallback', () {
    for (final farmer in [
      'secret@example.invalid',
      '+92 300 1234567',
      'Ali\nsecret@example.invalid',
    ]) {
      final text = buildCropShareText(
        listing().copyWith(
          location: 'House 42, Secret Road, Multan',
          farmerName: farmer,
        ),
        english,
      );
      for (final secret in [
        'internal-',
        'secret',
        'Secret Road',
        'House 42',
        '@',
        '1234567',
        '9876543',
        'access_token',
        'never-share-token',
        'image.jpg',
      ]) {
        expect(text, isNot(contains(secret)));
      }
      expect(text, contains('City: Not shared'));
      expect(text, contains('Farmer: Not shared'));
    }
    expect(
      buildCropShareText(listing().copyWith(location: ' multan '), english),
      contains('City: Multan'),
    );
  });

  test('only active status can be shared', () {
    expect(canShareCrop(listing().copyWith(status: ' ACTIVE ')), isTrue);
    for (final status in ['draft', 'sold_out', 'inactive', '']) {
      expect(canShareCrop(listing().copyWith(status: status)), isFalse);
    }
  });

  group('photo and text sharing', () {
    late Directory temp;
    setUp(() async {
      temp = await Directory.systemTemp.createTemp('crop-share-test-');
    });
    tearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });

    test(
      'downloads unauthenticated and shares a temporary image with text, then cleans up',
      () async {
        String? sharedPath;
        var textCalls = 0;
        final service = CropShareService(
          temporaryDirectory: () async => temp,
          clientFactory: () => MockClient((request) async {
            expect(request.method, 'GET');
            expect(request.headers.containsKey('authorization'), isFalse);
            return http.Response.bytes(
              [1, 2, 3],
              200,
              headers: {'content-type': 'image/jpeg'},
            );
          }),
          shareFiles: (files, text, position) async {
            sharedPath = files.single.path;
            expect(await File(sharedPath!).readAsBytes(), [1, 2, 3]);
            expect(files.single.mimeType, 'image/jpeg');
            expect(text, 'public text');
            expect(position, origin);
            return dismissed;
          },
          shareText: (_, __) async {
            textCalls++;
            return dismissed;
          },
        );
        expect(service.downloadTimeout, const Duration(seconds: 8));
        expect(
          await service.share(
            crop: listing(),
            text: 'public text',
            origin: origin,
          ),
          isTrue,
        );
        expect(textCalls, 0);
        expect(await File(sharedPath!).exists(), isFalse);
        expect(await temp.list().toList(), isEmpty);
      },
    );

    test(
      'native shareXFiles receives the downloaded photo, text and iPad origin',
      () async {
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        var calls = 0;
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls++;
          expect(call.method, 'shareFiles');
          final args = call.arguments as Map;
          expect(args['text'], 'public text');
          expect(args['mimeTypes'], ['image/png']);
          expect(args['originWidth'], origin.width);
          expect(
            await File((args['paths'] as List).single as String).exists(),
            isTrue,
          );
          return 'dev.fluttercommunity.plus/share/dismissed';
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        final service = CropShareService(
          temporaryDirectory: () async => temp,
          clientFactory: () => MockClient(
            (_) async => http.Response.bytes(
              [1, 2],
              200,
              headers: {'content-type': 'image/png'},
            ),
          ),
        );
        expect(
          await service.share(
            crop: listing(),
            text: 'public text',
            origin: origin,
          ),
          isTrue,
        );
        expect(calls, 1);
        expect(await temp.list().toList(), isEmpty);
      },
    );

    for (final failure in [
      '404',
      'network',
      'timeout',
      'html',
      'empty',
      'storage',
    ]) {
      test('$failure falls back once to text without throwing', () async {
        var textCalls = 0, fileCalls = 0;
        final pending = Completer<http.Response>();
        final service = CropShareService(
          downloadTimeout: const Duration(milliseconds: 5),
          temporaryDirectory: () async {
            if (failure == 'storage') {
              throw const FileSystemException('private path');
            }
            return temp;
          },
          clientFactory: () => MockClient((_) async {
            if (failure == 'network') {
              throw const SocketException('private host');
            }
            if (failure == 'timeout') return pending.future;
            return http.Response.bytes(
              failure == 'empty' ? [] : [1, 2],
              failure == '404' ? 404 : 200,
              headers: {
                'content-type': failure == 'html' ? 'text/html' : 'image/png',
              },
            );
          }),
          shareFiles: (_, __, ___) async {
            fileCalls++;
            return dismissed;
          },
          shareText: (text, position) async {
            textCalls++;
            expect(text, 'public text');
            expect(position, origin);
            return dismissed;
          },
        );
        expect(
          await service.share(
            crop: listing(),
            text: 'public text',
            origin: origin,
          ),
          isTrue,
        );
        if (failure == 'timeout') pending.complete(http.Response('late', 200));
        expect(textCalls, 1);
        expect(fileCalls, 0);
        expect(await temp.list().toList(), isEmpty);
      });
    }

    test('invalid/missing image URL shares text without a download', () async {
      var texts = 0;
      final service = CropShareService(
        clientFactory: () => throw StateError('should not download'),
        shareText: (_, __) async {
          texts++;
          return dismissed;
        },
      );
      for (final url in [
        '',
        'file:///private/local.jpg',
        'https://name:pass@example.invalid/a.jpg',
      ]) {
        expect(
          await service.share(
            crop: listing().copyWith(imageUrl: url),
            text: 'text',
            origin: origin,
          ),
          isTrue,
        );
      }
      expect(texts, 3);
    });

    test(
      'file sharing failure falls back; native text failure returns false',
      () async {
        var textCalls = 0;
        final service = CropShareService(
          temporaryDirectory: () async => temp,
          clientFactory: () => MockClient(
            (_) async => http.Response.bytes(
              [1],
              200,
              headers: {'content-type': 'image/png'},
            ),
          ),
          shareFiles: (_, __, ___) async =>
              throw PlatformException(code: 'file-share'),
          shareText: (_, __) async {
            textCalls++;
            throw PlatformException(code: 'text-share');
          },
        );
        expect(
          await service.share(crop: listing(), text: 'text', origin: origin),
          isFalse,
        );
        expect(textCalls, 1);
        expect(await temp.list().toList(), isEmpty);
      },
    );

    test('inactive crop or abandoned route never opens sharing', () async {
      var calls = 0;
      final service = CropShareService(
        shareText: (_, __) async {
          calls++;
          return dismissed;
        },
      );
      expect(
        await service.share(
          crop: listing().copyWith(status: 'draft'),
          text: 'text',
          origin: origin,
        ),
        isFalse,
      );
      expect(
        await service.share(
          crop: listing().copyWith(imageUrl: ''),
          text: 'text',
          origin: origin,
          isCurrent: () => false,
        ),
        isFalse,
      );
      expect(calls, 0);
    });
  });

  testWidgets(
    'native share gets Urdu text and origin; double taps are blocked until dismissal',
    (tester) async {
      final pending = Completer<String>();
      var calls = 0;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls++;
        expect(call.method, 'share');
        final args = call.arguments as Map;
        expect(args['text'], contains('قیمت: روپے'));
        expect(args['originWidth'], greaterThan(0));
        return pending.future;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(
        host(
          CropShareButton(crop: listing().copyWith(imageUrl: '')),
          urdu: true,
        ),
      );
      final button = find.byType(IconButton);
      await tester.tap(button);
      await tester.tap(button);
      await tester.pump();
      expect(calls, 1);
      expect(tester.widget<IconButton>(button).onPressed, isNull);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      pending.complete('dev.fluttercommunity.plus/share/dismissed');
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(button).onPressed, isNotNull);
      expect(find.byType(SnackBar), findsNothing);
    },
  );

  testWidgets('share errors are readable and permit retry', (tester) async {
    final service = CropShareService(
      shareText: (_, __) async => throw PlatformException(code: 'private-code'),
    );
    await tester.pumpWidget(
      host(
        CropShareButton(
          crop: listing().copyWith(imageUrl: ''),
          service: service,
        ),
      ),
    );
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    expect(
      find.text('Unable to open sharing. Please try again.'),
      findsOneWidget,
    );
    expect(find.textContaining('private-code'), findsNothing);
    expect(
      tester.widget<IconButton>(find.byType(IconButton)).onPressed,
      isNotNull,
    );
  });

  testWidgets(
    'buyer app bar and farmer card expose share only for active crops',
    (tester) async {
      // Keep the existing card layout at its standard width; no new row squeezed in.
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final status in ['active', 'draft', 'sold_out']) {
        final crop = listing().copyWith(status: status, imageUrl: '');
        await tester.pumpWidget(
          host(BuyerCropDetailScreen(key: ValueKey(status), crop: crop)),
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.byIcon(Icons.share_outlined),
          ),
          status == 'active' ? findsOneWidget : findsNothing,
        );
        await tester.pumpWidget(
          host(MyCropCard(crop: crop, onEdit: () {}, onDelete: () {})),
        );
        await tester.pumpAndSettle();
        expect(
          find.byIcon(Icons.share_outlined),
          status == 'active' ? findsOneWidget : findsNothing,
        );
        expect(find.text('Edit'), findsOneWidget);
        expect(find.text('Delete'), findsOneWidget);
      }
    },
  );
}
