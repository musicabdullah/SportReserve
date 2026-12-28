import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

/// Najmanja forma po obrascu iz `flutter-app.md`: jedno polje, slanje kroz [ApiFormState].
class _EmailForm extends StatefulWidget {
  const _EmailForm(this.action);

  final Future<void> Function(String email) action;

  @override
  State<_EmailForm> createState() => _EmailFormState();
}

class _EmailFormState extends State<_EmailForm> with ApiFormState<_EmailForm> {
  final _email = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        children: [
          SrTextField(
            label: 'Email',
            controller: _email,
            validator: Validators.email,
            forceErrorText: serverError('email'),
            onChanged: clearServerError,
          ),
          FormErrorText(apiError?.message),
          SubmitButton(
            label: 'Pošalji',
            busy: busy,
            onPressed: () => submit(() => widget.action(_email.text)),
          ),
        ],
      ),
    );
  }
}

Future<void> _pump(
  WidgetTester tester,
  Future<void> Function(String email) action,
) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(body: _EmailForm(action)),
  ),
);

void main() {
  testWidgets('labela je iznad polja velikim slovima', (tester) async {
    await _pump(tester, (_) async {});
    expect(find.text('EMAIL'), findsOneWidget);
  });

  testWidgets('neispravan format se vidi ispod polja i ne šalje se', (
    tester,
  ) async {
    var calls = 0;
    await _pump(tester, (_) async => calls++);

    await tester.enterText(find.byType(TextFormField), 'mobile');
    await tester.tap(find.text('Pošalji'));
    await tester.pump();

    expect(find.text(Validators.emailFormatMessage), findsOneWidget);
    expect(calls, 0);
  });

  testWidgets(
    'greška backenda za polje se vidi ispod polja i nestaje na izmjenu',
    (tester) async {
      await _pump(
        tester,
        (_) async => throw const ApiException(
          400,
          'Podaci nisu ispravni.',
          fieldErrors: {
            'email': ['Email je već registrovan.'],
          },
        ),
      );

      await tester.enterText(find.byType(TextFormField), 'mobile@example.com');
      await tester.tap(find.text('Pošalji'));
      await tester.pumpAndSettle();

      expect(find.text('Email je već registrovan.'), findsOneWidget);
      expect(find.text('Podaci nisu ispravni.'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField), 'drugi@example.com');
      await tester.pump();

      expect(find.text('Email je već registrovan.'), findsNothing);
      expect(find.text('Podaci nisu ispravni.'), findsNothing);
    },
  );

  testWidgets('dugme je onemogućeno dok zahtjev traje', (tester) async {
    final request = Completer<void>();
    await _pump(tester, (_) => request.future);

    await tester.enterText(find.byType(TextFormField), 'mobile@example.com');
    await tester.tap(find.text('Pošalji'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    request.complete();
    await tester.pumpAndSettle();
    expect(find.text('Pošalji'), findsOneWidget);
  });

  testWidgets('visina polja: jedan red ako nije zadano drugačije', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(
          body: Column(
            children: [
              SrTextField(label: 'Naziv'),
              SrTextField(label: 'Napomena', maxLines: 3),
            ],
          ),
        ),
      ),
    );
    final fields = tester.widgetList<TextField>(find.byType(TextField));
    expect(fields.map((field) => field.maxLines), [1, 3]);
  });
}
