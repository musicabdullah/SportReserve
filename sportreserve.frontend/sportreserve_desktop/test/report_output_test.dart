import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportreserve_desktop/features/reports/data/report_output.dart';

const _channel = MethodChannel('net.nfet.printing');

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;

  /// Glumi štampač koji posao završi s [result].
  void completePrintingWith(Map<String, Object?> result) {
    messenger.setMockMethodCallHandler(_channel, (call) async {
      final job = (call.arguments as Map<Object?, Object?>)['job'];
      await messenger.handlePlatformMessage(
        _channel.name,
        _channel.codec.encodeMethodCall(
          MethodCall('onCompleted', {'job': job, ...result}),
        ),
        (_) {},
      );
      return 1;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
  }

  Future<void> print() =>
      const ReportOutput().printDocument(Uint8List(0), 'izvjestaj.pdf');

  test('greška štampača je izuzetak koji ekran hvata', () async {
    completePrintingWith({'completed': false, 'error': 'Nema štampača'});

    await expectLater(print(), throwsException);
  });

  test('odustajanje od štampe nije greška', () async {
    completePrintingWith({'completed': false});

    await expectLater(print(), completes);
  });
}
