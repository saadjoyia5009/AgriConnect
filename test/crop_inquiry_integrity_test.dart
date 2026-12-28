import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:agriconnect/models/crop_model.dart';
import 'package:agriconnect/providers/buyer_inquiry_provider.dart';
import 'package:agriconnect/providers/crop_provider.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/screens/buyer/send_inquiry_screen.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/crop_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final crop = CropModel.fromJson({
    'id': 8,
    'name': 'Wheat',
    'category': 'grains',
    'quantity': '12.50',
    'price_per_unit': '45.00',
    'status': 'active',
    'unit': 'kg',
  });

  late SessionClient previous;
  late Future<http.Response> Function(http.Request) respond;
  late List<http.Request> requests;
  setUp(() {
    previous = ApiService.client;
    FlutterSecureStorage.setMockInitialValues({'access_token': 'test-access'});
    SharedPreferences.setMockInitialValues({});
    requests = [];
    respond = (_) async => throw StateError('Unexpected API call');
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

  test(
    'invalid crop values never become different amounts on POST or PATCH',
    () async {
      for (final invalid in [
        for (final text in [
          '-1',
          'NaN',
          'Infinity',
          '1e3',
          '1,5',
          '5.123',
          '100000000',
          '1 kg',
        ]) ...[crop.copyWith(quantity: text), crop.copyWith(price: text)],
        crop.copyWith(price: '0'),
        crop.copyWith(quantity: '0'),
        crop.copyWith(status: 'Sold Out'),
        crop.copyWith(status: 'unknown'),
      ]) {
        await expectLater(CropService.addCrop(invalid), throwsException);
        await expectLater(
          CropService.updateCrop(invalid, originalCrop: crop),
          throwsException,
        );
      }
      expect(requests, isEmpty);
    },
  );

  test('stock and status stay consistent in partial updates', () {
    Map<String, String> patch(CropModel edited) =>
        CropService.buildUpdateFields(edited, crop);
    expect(patch(crop.copyWith(quantity: '12.5', price: '45')), isEmpty);
    expect(patch(crop.copyWith(quantity: '0', status: 'Sold Out')), {
      'quantity': '0',
      'status': 'sold_out',
    });
    expect(patch(crop.copyWith(quantity: '0', status: 'draft')), {
      'quantity': '0',
      'status': 'draft',
    });
    expect(patch(crop.copyWith(quantity: '0.01', price: '99999999.99')), {
      'quantity': '0.01',
      'price_per_unit': '99999999.99',
    });
  });

  test(
    'multipart preserves decimals and the provider exposes server errors',
    () async {
      respond = (_) async =>
          http.Response('{"quantity":["Check the stock."]}', 400);
      final provider = CropProvider();
      expect(await provider.addCrop(crop), isFalse);
      expect(provider.errorMessage, contains('Check the stock.'));
      expect(provider.isSubmitting, isFalse);
      final body = requests.single.body;
      expect(body, contains('name="quantity"\r\n\r\n12.50\r\n'));
      expect(body, contains('name="price_per_unit"\r\n\r\n45.00\r\n'));
    },
  );

  test(
    'crop preview checks size, format and decodability before upload',
    () async {
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
      );
      Future<Uint8List> read(Uint8List bytes) =>
          CropService.readCropImage(XFile.fromData(bytes, name: 'crop.png'));
      expect(await read(png), png);
      for (final invalid in [
        Uint8List(0),
        Uint8List(16),
        png.sublist(0, 12),
        Uint8List(5 * 1024 * 1024 + 1)..setAll(0, png),
      ]) {
        await expectLater(read(invalid), throwsException);
        await expectLater(
          CropService.addCrop(
            crop,
            imageFile: XFile.fromData(png, name: 'crop.png'),
            imageBytes: invalid,
          ),
          throwsException,
        );
      }
      expect(requests, isEmpty);
    },
  );

  testWidgets('pasted inquiry values stay intact for validation', (
    tester,
  ) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => LanguageProvider()),
          ChangeNotifierProvider(create: (_) => BuyerInquiryProvider()),
        ],
        child: MaterialApp(home: SendInquiryScreen(crop: crop)),
      ),
    );
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '1e3');
    await tester.enterText(fields.at(1), '2.345');
    final form = tester.state<FormState>(find.byType(Form));
    expect(form.validate(), isFalse);
    await tester.pump();
    expect(find.text('1e3'), findsOneWidget);
    expect(find.text('2.345'), findsOneWidget);
    expect(find.text('Enter a valid quantity'), findsOneWidget);
    expect(find.text('Enter a valid offered price'), findsOneWidget);
    expect(requests, isEmpty);
  });

  Future<bool> send(
    BuyerInquiryProvider provider, {
    String quantity = '1.25',
    String price = '0.01',
  }) => provider.sendInquiry(
    crop: crop,
    quantity: quantity,
    offerPrice: price,
    deliveryDate: '2030-01-02',
    message: 'Interested in this crop.',
  );

  test('inquiries require positive decimal quantity and offer', () async {
    final provider = BuyerInquiryProvider();
    for (final invalid in [
      '',
      '0.00',
      '-1',
      'NaN',
      'Infinity',
      '1e3',
      '1.234',
      '100000000',
    ]) {
      expect(await send(provider, quantity: invalid), isFalse);
      expect(await send(provider, price: invalid), isFalse);
    }
    expect(requests, isEmpty);
    expect(provider.allInquiries, isEmpty);
  });

  test(
    'double submit sends once and a pending conflict allows retry without phantom data',
    () async {
      const conflict = 'You already have a pending inquiry for this crop.';
      final first = Completer<http.Response>();
      respond = (_) => first.future;
      final provider = BuyerInquiryProvider();
      final pending = send(provider);
      expect(await send(provider), isFalse);
      first.complete(http.Response('{"crop":["$conflict"]}', 400));
      expect(await pending, isFalse);
      expect(provider.errorMessage, conflict);
      expect(provider.allInquiries, isEmpty);
      expect(provider.isSubmitting, isFalse);
      final payload = jsonDecode(requests.single.body);
      expect(payload['quantity_requested'], '1.25');
      expect(payload['offered_price'], '0.01');
      respond = (_) async =>
          http.Response('{"data":{"id":42,"crop":8,"status":"pending"}}', 201);
      expect(await send(provider), isTrue);
      expect(provider.errorMessage, isNull);
      expect(provider.allInquiries.single.id, '42');
      expect(requests, hasLength(2));
    },
  );
}
