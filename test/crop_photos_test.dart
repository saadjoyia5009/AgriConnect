import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:agriconnect/models/crop_model.dart';
import 'package:agriconnect/providers/crop_provider.dart';
import 'package:agriconnect/screens/farmer/add_crop_screen.dart';
import 'package:agriconnect/screens/farmer/edit_crop_screen.dart';
import 'package:agriconnect/widgets/crop_form/crop_text_field.dart';
import 'package:agriconnect/widgets/crop_form/crop_submit_button.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/crop_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:agriconnect/utils/crop_photo_error.dart';
import 'package:agriconnect/widgets/crop_form/crop_photo_editor.dart';
import 'package:agriconnect/widgets/crop_form/crop_photo_strip.dart';
import 'package:agriconnect/widgets/crop_photo_carousel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
// Stub the existing geocoding plugin only; no platform services in photo tests.
// ignore: depend_on_referenced_packages
import 'package:geocoding_platform_interface/geocoding_platform_interface.dart'
    as geo;

final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
);
Map<String, dynamic> cropData({int extras = 1, bool cover = true}) => {
  'farm_location': 'Faisalabad',
  'id': 8,
  'name': 'Wheat',
  'category': 'grains',
  'status': 'active',
  'quantity': 12,
  'price_per_unit': 45,
  'unit': 'per 40 kg',
  'is_organic': false,
  'is_delivery_available': false,
  'is_premium_grade': true,
  'image': cover ? 'https://example.com/cover.png' : null,
  'images': [
    if (cover)
      {'id': null, 'url': 'https://example.com/cover.png', 'is_cover': true},
    for (var i = 0; i < extras; i++)
      {
        'id': 42 + i,
        'url': 'https://example.com/extra$i.png',
        'is_cover': false,
      },
  ],
};
CropModel crop({int extras = 1, bool cover = true}) =>
    CropModel.fromJson(cropData(extras: extras, cover: cover));
XFile file([String name = 'photo.png']) => XFile.fromData(png, name: name);
CropPhotoUpload upload() => CropPhotoUpload(file(), png);
http.Response response(Object data, [int status = 200]) =>
    http.Response(jsonEncode(data), status);

class TestGeocoding extends geo.Geocoding {
  TestGeocoding(super.params) : super.implementation();
}

class TestGeocodingFactory extends geo.GeocodingPlatformFactory {
  @override
  geo.Geocoding createGeocoding(geo.GeocodingCreationParams params) =>
      TestGeocoding(params);
}

class TestPicker extends ImagePicker {
  TestPicker(this.files);
  final List<XFile> files;
  int calls = 0;
  @override
  Future<List<XFile>> pickMultiImage({
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    int? limit,
    bool requestFullMetadata = true,
  }) async {
    calls++;
    expect(maxWidth, 1920);
    expect(imageQuality, 80);
    return files;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SessionClient previous;
  late List<http.Request> requests;
  late Future<http.Response> Function(http.Request) respond;
  setUp(() {
    previous = ApiService.client;
    FlutterSecureStorage.setMockInitialValues({
      'access_token': 'isolated-test-token',
    });
    SharedPreferences.setMockInitialValues({});
    requests = [];
    respond = (_) async => throw StateError('Unexpected request');
    ApiService.client = SessionClient(
      MockClient((request) {
        requests.add(request);
        return respond(request);
      }),
    );
  });
  tearDown(() {
    ApiService.client.close();
    ApiService.client = previous;
  });

  test('parses ordered cover and extra IDs without changing cover URL', () {
    final model = crop();
    expect(model.images.length, 2);
    expect(model.images.first.id, isNull);
    expect(model.images.first.isCover, isTrue);
    expect(model.images.last.id, 42);
    expect(model.images.last.isCover, isFalse);
    expect(model.imageUrl, 'https://example.com/cover.png');
    expect(CropModel.fromJson(model.toJson()).images.last.id, 42);
  });

  test(
    'missing/empty images use cover only for display; no photos is empty',
    () {
      for (final data in [
        cropData()..remove('images'),
        cropData()..['images'] = [],
        cropData()..['images'] = null,
      ]) {
        final model = CropModel.fromJson(data);
        expect(model.images, isEmpty);
        expect(model.displayImages.single.isCover, isTrue);
        expect(model.displayImages.single.url, model.imageUrl);
      }
      expect(crop(cover: false, extras: 0).displayImages, isEmpty);
      expect(crop(cover: false).displayImages.single.id, 42);
      expect(crop(cover: false).imageUrl, isEmpty);
    },
  );

  test('copyWith preserves photos and non-default flags; name-only diff', () {
    final original = crop();
    final edited = original.copyWith(name: 'New wheat');
    expect(edited.images, same(original.images));
    expect(edited.isPremiumGrade, isTrue);
    expect(edited.isOrganic, isFalse);
    expect(edited.isReadyToShip, isFalse);
    expect(edited.unit, 'per 40 kg');
    expect(CropService.buildUpdateFields(edited, original), {
      'name': 'New wheat',
    });
  });

  test(
    'five-photo count includes existing cover and allows five extras without cover',
    () {
      for (var existing = 0; existing <= 5; existing++) {
        CropService.validatePhotoCount(existing, 5 - existing);
        expect(
          () => CropService.validatePhotoCount(existing, 6 - existing),
          throwsException,
        );
      }
    },
  );

  test(
    'batch validation rejects oversized, corrupt, unsupported and too many files',
    () async {
      final valid = await CropService.preparePhotos([file()], existingCount: 4);
      expect(valid.single.bytes, png);
      for (final bytes in [
        Uint8List(0),
        png.sublist(0, 12),
        Uint8List.fromList(utf8.encode('GIF89a invalid image')),
        Uint8List(5 * 1024 * 1024 + 1)..setAll(0, png),
      ]) {
        await expectLater(
          CropService.preparePhotos([
            file(),
            XFile.fromData(bytes, name: 'fake.png'),
          ], existingCount: 0),
          throwsException,
        );
      }
      await expectLater(
        CropService.preparePhotos([file(), file()], existingCount: 4),
        throwsException,
      );
      expect(requests, isEmpty);
    },
  );

  test(
    'create sends first cover and repeated extras in one authenticated request',
    () async {
      respond = (_) async =>
          response({'message': 'Created', 'data': cropData(extras: 4)}, 201);
      await CropService.addCrop(
        crop(),
        imageFile: file('cover.png'),
        imageBytes: png,
        extraImages: List.generate(4, (_) => upload()),
      );
      expect(requests, hasLength(1));
      final request = requests.single;
      expect(request.method, 'POST');
      expect(request.url.path, '/api/crops/');
      expect(request.headers['Authorization'], 'Bearer isolated-test-token');
      final body = latin1.decode(request.bodyBytes);
      expect('name="image"'.allMatches(body).length, 1);
      expect('name="extra_images"'.allMatches(body).length, 4);
      expect(body, isNot(contains('name="images"')));
    },
  );

  test('invalid create/add batches never send a partial upload', () async {
    final invalid = CropPhotoUpload(file(), Uint8List(0));
    await expectLater(
      CropService.addCrop(
        crop(),
        imageFile: file(),
        extraImages: [upload(), invalid],
      ),
      throwsException,
    );
    await expectLater(
      CropService.addCrop(
        crop(),
        imageFile: file(),
        extraImages: List.generate(5, (_) => upload()),
      ),
      throwsException,
    );
    await expectLater(
      CropService.addPhotos(crop(), [upload(), invalid]),
      throwsException,
    );
    await expectLater(
      CropService.addPhotos(crop(extras: 4), [upload()]),
      throwsException,
    );
    await expectLater(CropService.addPhotos(crop(), []), throwsException);
    expect(requests, isEmpty);
  });

  test(
    'add endpoint sends only extras and parses updated crop envelope',
    () async {
      respond = (_) async =>
          response({'message': 'Added', 'data': cropData(extras: 3)}, 201);
      final updated = await CropService.addPhotos(crop(), [upload(), upload()]);
      expect(updated.images, hasLength(4));
      final request = requests.single;
      expect(request.url.path, '/api/crops/8/images/');
      expect(request.method, 'POST');
      final body = latin1.decode(request.bodyBytes);
      expect('name="extra_images"'.allMatches(body).length, 2);
      expect(body, isNot(contains('name="image"')));
      expect(body, isNot(contains('name="name"')));
    },
  );

  test('photo errors preserve nested backend validation text', () async {
    respond = (_) async => response({
      'extra_images': {
        '0': ['Invalid image data.'],
      },
    }, 400);
    await expectLater(
      CropService.addPhotos(crop(), [upload()]),
      throwsA(
        isA<ApiException>().having(
          (error) => error.message,
          'message',
          contains('Invalid image data.'),
        ),
      ),
    );
  });

  test(
    'delete uses exact extra URL and supports empty 204; refresh parses raw crop',
    () async {
      respond = (request) async => request.method == 'DELETE'
          ? http.Response('', 204)
          : response(cropData(extras: 0));
      await CropService.deletePhoto('8', 42);
      final updated = await CropService.fetchCrop('8');
      expect(requests.map((request) => request.url.path), [
        '/api/crops/8/images/42/',
        '/api/crops/8/',
      ]);
      expect(requests.first.method, 'DELETE');
      expect(requests.first.body, isEmpty);
      expect(updated.images.single.isCover, isTrue);
    },
  );

  test(
    'name-only actual multipart PATCH never includes photo or flag fields',
    () async {
      respond = (_) async => response({'data': cropData()});
      final original = crop();
      await CropService.updateCrop(
        original.copyWith(name: 'New wheat'),
        originalCrop: original,
      );
      expect(requests.single.method, 'PATCH');
      final body = latin1.decode(requests.single.bodyBytes);
      expect(RegExp('name="[^"]+"').allMatches(body).map((m) => m.group(0)), [
        'name="name"',
      ]);
      expect(body, contains('New wheat'));
    },
  );

  test(
    'provider ignores duplicate create while request is in flight',
    () async {
      final gate = Completer<http.Response>();
      respond = (request) async =>
          request.method == 'POST' ? gate.future : response({});
      final provider = CropProvider();
      final first = provider.addCrop(crop());
      expect(await provider.addCrop(crop()), isFalse);
      gate.complete(response({'data': cropData()}, 201));
      expect(await first, isTrue);
      expect(
        requests.where((request) => request.method == 'POST'),
        hasLength(1),
      );
      provider.dispose();
    },
  );

  test('known photo errors have Urdu translations', () {
    final lang = LanguageProvider(initialLocale: const Locale('ur'));
    expect(
      cropPhotoError(Exception('Image must be at most 5 MB.'), lang),
      contains('حجم'),
    );
    expect(
      cropPhotoError(const ApiException(403, 'Forbidden'), lang),
      contains('تصاویر'),
    );
    lang.dispose();
  });

  Future<void> editor(
    WidgetTester tester, {
    TestPicker? picker,
    ValueChanged<CropModel>? changed,
    ValueChanged<bool>? blocked,
    CropModel? initial,
  }) async {
    var current = initial ?? crop();
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => LanguageProvider(),
        child: MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => CropPhotoEditor(
                crop: current,
                imagePicker: picker,
                onChanged: (value) {
                  setState(() => current = value);
                  changed?.call(value);
                },
                onBlockedChanged: blocked ?? (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('carousel swipes with dots, falls back to cover, handles empty', (
    tester,
  ) async {
    Future<void> show(CropModel model) async {
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => LanguageProvider(),
          child: MaterialApp(
            home: CropPhotoCarousel(photos: model.displayImages),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(crop());
    expect(find.byKey(const ValueKey('photo-dot-1')), findsOneWidget);
    await tester.drag(find.byType(PageView), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Container>(find.byKey(const ValueKey('photo-dot-1')))
          .constraints!
          .maxWidth,
      12,
    );
    await show(CropModel.fromJson(cropData()..remove('images')));
    expect(find.byType(Image), findsOneWidget);
    expect(find.byKey(const ValueKey('photo-dot-1')), findsNothing);
    await show(crop(cover: false, extras: 0));
    expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
  });

  testWidgets(
    'thumbnail strip labels first selected as cover; remove callback works in Urdu',
    (tester) async {
      int? removed;
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => LanguageProvider(initialLocale: const Locale('ur')),
          child: MaterialApp(
            home: Scaffold(
              body: CropPhotoStrip(
                selected: [png, png],
                firstSelectedIsCover: true,
                onRemoveSelected: (i) => removed = i,
              ),
            ),
          ),
        ),
      );
      expect(find.text('سرورق'), findsOneWidget);
      await tester.tap(find.byType(IconButton).first);
      expect(removed, 0);
    },
  );

  testWidgets(
    'delete requires confirmation, never deletes cover, then refreshes strip',
    (tester) async {
      respond = (request) async => request.method == 'DELETE'
          ? http.Response('', 204)
          : response(cropData(extras: 0));
      CropModel? updated;
      await editor(tester, changed: (value) => updated = value);
      expect(find.byTooltip('Remove photo'), findsOneWidget);
      await tester.tap(find.byTooltip('Remove photo'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(requests, isEmpty);
      await tester.runAsync(() async {
        await tester.tap(find.text('Delete'));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(
        requests.map((r) => r.method),
        ['DELETE', 'GET'],
        reason: tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data)
            .join(' | '),
      );
      expect(updated, isNotNull);
      expect(updated!.images, hasLength(1));
      expect(find.byTooltip('Remove photo'), findsNothing);
      expect(requests.map((r) => r.method), ['DELETE', 'GET']);
    },
  );

  testWidgets(
    'failed deletion leaves photos and readable error; cancel sends nothing',
    (tester) async {
      respond = (_) async => response({'detail': 'Forbidden'}, 403);
      await editor(tester);
      await tester.tap(find.byTooltip('Remove photo'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(requests, isEmpty);
      await tester.tap(find.byTooltip('Remove photo'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.runAsync(() async {
        await tester.tap(find.text('Delete'));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(find.byTooltip('Remove photo'), findsOneWidget);
      expect(
        find.text('You cannot manage photos for this crop.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'committed deletion with failed refetch requires GET retry, not another delete',
    (tester) async {
      var fail = true;
      respond = (request) async {
        if (request.method == 'DELETE') return http.Response('', 204);
        if (fail) throw http.ClientException('offline');
        return response(cropData(extras: 0));
      };
      await editor(tester);
      await tester.tap(find.byTooltip('Remove photo'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.runAsync(() async {
        await tester.tap(find.text('Delete'));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(find.text('Reload photos'), findsOneWidget);
      fail = false;
      await tester.runAsync(() async {
        await tester.tap(find.text('Reload photos'));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(requests.map((r) => r.method), ['DELETE', 'GET', 'GET']);
      expect(find.byTooltip('Remove photo'), findsNothing);
    },
  );

  testWidgets(
    'failed upload stays pending, blocks save and retries same batch explicitly',
    (tester) async {
      var fail = true;
      respond = (_) async => fail
          ? response({
              'extra_images': ['Photo rejected.'],
            }, 400)
          : response({'data': cropData(extras: 2)}, 201);
      var blocked = false;
      final picker = TestPicker([file()]);
      await editor(tester, picker: picker, blocked: (value) => blocked = value);
      await tester.runAsync(() async {
        await tester.tap(find.text('Add photos'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(blocked, isTrue);
      expect(find.text('Photo rejected.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(picker.calls, 1);
      fail = false;
      await tester.runAsync(() async {
        await tester.tap(find.text('Retry'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(requests, hasLength(2));
      expect(blocked, isFalse);
      expect(find.text('Photos updated.'), findsOneWidget);
    },
  );

  testWidgets(
    'double photo taps create one upload; ambiguous failure requires reconciliation',
    (tester) async {
      final gate = Completer<http.Response>();
      respond = (request) async => request.method == 'POST'
          ? gate.future
          : response(cropData(extras: 2));
      final picker = TestPicker([file()]);
      await editor(tester, picker: picker);
      await tester.runAsync(() async {
        await tester.tap(find.text('Add photos'));
        await tester.tap(find.text('Add photos'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
      expect(picker.calls, 1);
      expect(requests, hasLength(1));
      gate.completeError(http.ClientException('connection lost'));
      await tester.pumpAndSettle();
      expect(find.text('Reload photos'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
      await tester.runAsync(() async {
        await tester.tap(find.text('Reload photos'));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(requests.map((r) => r.method), ['POST', 'GET']);
      expect(
        find.text('Photos reloaded. Check the list before adding again.'),
        findsOneWidget,
      );
    },
  );
  test('exactly 5 MiB decodable image is accepted', () async {
    final atLimit = Uint8List(5 * 1024 * 1024)..setAll(0, png);
    expect(
      (await CropService.readCropImage(
        XFile.fromData(atLimit, name: 'photo.png'),
      )).length,
      5 * 1024 * 1024,
    );
  });

  testWidgets(
    'Add Crop picks five photos, blocks duplicate picks and promotes next cover after removal',
    (tester) async {
      geo.GeocodingPlatformFactory.instance = TestGeocodingFactory();
      final cacheDirectory = Directory.systemTemp.createTempSync(
        'agriconnect_photos_test_',
      );
      final cache = await tester.runAsync(
        () async => BuiltInMapCachingProvider.getOrCreateInstance(
          cacheDirectory: cacheDirectory.path,
        ),
      );
      addTearDown(() async {
        await cache!.destroy(deleteCache: true);
        if (cacheDirectory.existsSync()) {
          cacheDirectory.deleteSync(recursive: true);
        }
      });
      final picker = TestPicker(List.generate(5, (_) => file()));
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => LanguageProvider()),
            ChangeNotifierProvider(create: (_) => CropProvider()),
          ],
          child: MaterialApp(home: AddCropScreen(imagePicker: picker)),
        ),
      );
      await tester.runAsync(() async {
        await tester.tap(find.text('Add photos'));
        await tester.tap(find.text('Add photos'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
      expect(picker.calls, 1);
      expect(
        tester.widget<CropPhotoStrip>(find.byType(CropPhotoStrip)).selected,
        hasLength(5),
      );
      expect(find.text('Cover'), findsOneWidget);
      await tester.tap(find.text('Add photos'));
      expect(picker.calls, 1);
      await tester.tap(find.byTooltip('Remove photo').first);
      await tester.pump();
      expect(
        tester.widget<CropPhotoStrip>(find.byType(CropPhotoStrip)).selected,
        hasLength(4),
      );
      expect(find.text('Cover'), findsOneWidget);
      expect(requests, isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Edit Crop refreshes deleted photo without resetting unsaved name or PATCH fields',
    (tester) async {
      respond = (request) async {
        if (request.method == 'DELETE') return http.Response('', 204);
        if (request.method == 'PATCH') {
          return response({
            'data': cropData(extras: 0)..['name'] = 'Updated wheat',
          });
        }
        if (request.url.path.endsWith('dashboard-stats/')) return response({});
        return response(cropData(extras: 0));
      };
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => LanguageProvider()),
            ChangeNotifierProvider(create: (_) => CropProvider()),
          ],
          child: MaterialApp(
            onGenerateRoute: (settings) => MaterialPageRoute<void>(
              settings: RouteSettings(name: settings.name, arguments: crop()),
              builder: (_) => settings.name == '/myCrops'
                  ? const Scaffold(body: Text('Crop list'))
                  : const EditCropScreen(),
            ),
          ),
        ),
      );
      final name = tester
          .widgetList<CropTextField>(find.byType(CropTextField))
          .first
          .controller;
      name.text = 'Updated wheat';
      await tester.ensureVisible(find.byTooltip('Remove photo'));
      await tester.tap(find.byTooltip('Remove photo'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.runAsync(() async {
        await tester.tap(find.text('Delete'));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(name.text, 'Updated wheat');
      expect(
        tester
            .widget<CropPhotoEditor>(find.byType(CropPhotoEditor))
            .crop
            .images,
        hasLength(1),
      );
      await tester.runAsync(() async {
        await tester.tap(find.byType(CropSubmitButton));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      final patch = requests.singleWhere((r) => r.method == 'PATCH');
      final fields = RegExp(
        'name="[^"]+"',
      ).allMatches(latin1.decode(patch.bodyBytes)).map((m) => m.group(0));
      expect(fields, ['name="name"']);
      expect(find.text('Crop list'), findsOneWidget);
    },
  );
}
