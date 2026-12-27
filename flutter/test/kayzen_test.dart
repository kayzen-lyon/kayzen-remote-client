// Kayzen Remote: checks the rules of the screens and draws them in `screens/`.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/kayzen/views.dart';
import 'package:flutter_test/flutter_test.dart';

const mine = '600000000';
final other = '${97 * 8000000 + 1}';

Future<void> font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(File('assets/kayzen/$f')
        .readAsBytes()
        .then((b) => ByteData.view(b.buffer)));
  }
  await loader.load();
}

void main() {
  setUpAll(() async {
    kzFrench = true;
    await font('Outfit', ['Outfit-Bold.ttf']);
    await font('Plus Jakarta Sans',
        ['PlusJakartaSans-Regular.ttf', 'PlusJakartaSans-Bold.ttf']);
  });

  Future<void> show(WidgetTester t, Widget w, Size size) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(useMaterial3: false, fontFamily: 'Plus Jakarta Sans'),
        home: Scaffold(backgroundColor: Colors.white, body: w)));
    await t.pump(const Duration(milliseconds: 300));
  }

  Future<void> draw(String name) => expectLater(
      find.byType(MaterialApp), matchesGoldenFile('screens/$name.png'));

  KzHomeView home(
          {bool? online = true, void Function(String)? onConnect}) =>
      KzHomeView(
          number: mine,
          online: online,
          onConnect: onConnect ?? (_) {},
          onLicences: () {});

  test('numbers', () {
    expect(isKayzenNumber(mine), isTrue);
    expect(isKayzenNumber(formatNumber(other)), isTrue);
    for (final bad in ['', '387460502', '600000001', '1234567890', 'abc']) {
      expect(isKayzenNumber(bad), isFalse, reason: bad);
    }
    expect(formatNumber('123456789'), '123 456 789');
  });

  for (final french in [true, false]) {
    testWidgets('home, french: $french', (t) async {
      kzFrench = french;
      addTearDown(() => kzFrench = true);
      await show(t, home(), const Size(900, 456));
      await draw(french ? '1-home' : '1-home-en');
    });
  }

  testWidgets('home without connection', (t) async {
    String? called;
    await show(t, home(online: false, onConnect: (n) => called = n),
        const Size(900, 456));
    expect(find.text('600 000 000'), findsNothing);
    await t.tap(find.text('Se connecter'));
    expect(called, isNull);
    await draw('1-home-offline');
  });

  testWidgets('only a right number connects', (t) async {
    String? called;
    await show(
        t, home(onConnect: (n) => called = n), const Size(900, 456));
    Future<void> attempt(String s) async {
      await t.enterText(find.byType(TextField), s);
      await t.tap(find.text('Se connecter'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
    }

    await attempt('12');
    expect(find.text('Le numéro comporte 9 chiffres.'), findsOneWidget);
    await attempt(mine);
    expect(find.textContaining('votre propre numéro'), findsOneWidget);
    await attempt('700 000 000');
    expect(find.textContaining('ne va pas'), findsOneWidget);
    expect(called, isNull);
    await draw('1-home-error');
    await attempt(' ${formatNumber(other)} x');
    expect(called, other);
  });

  testWidgets('waiting', (t) async {
    var cancelled = false;
    await show(
        t,
        Center(
            child: SizedBox(
                width: 500,
                child: KzWaitingView(onCancel: () => cancelled = true))),
        const Size(700, 420));
    await draw('2-waiting');
    await t.tap(find.text('Annuler'));
    expect(cancelled, isTrue);
  });

  for (final state in KzVisit.values) {
    for (final files in [false, true]) {
      testWidgets('visit ${state.name}, files: $files', (t) async {
        final calls = <String>[];
        await show(
            t,
            KzVisitView(
                name: 'Kayzen Lyon',
                state: state,
                files: files,
                onAccept: () => calls.add('accept'),
                onStop: () => calls.add('stop'),
                onMessage: () => calls.add('message'),
                onClose: () => calls.add('close')),
            const Size(396, 442));
        await draw('3-visit-${state.name}${files ? '-files' : ''}');
        switch (state) {
          case KzVisit.asking:
            await t.tap(find.text('Refuser'));
            await t.tap(find.text('Accepter'));
            expect(calls, ['stop', 'accept']);
          case KzVisit.inProgress:
            await t.tap(find.text('Arrêter'));
            expect(calls, ['stop']);
          case KzVisit.ended:
            await t.tap(find.text('Fermer'));
            expect(calls, ['close']);
        }
      });
    }
  }

  testWidgets('session bar', (t) async {
    final calls = <String>[];
    await show(
        t,
        Align(
            alignment: Alignment.topRight,
            child: KzSessionBar(
                connected: true,
                onNextScreen: () => calls.add('screen'),
                onFiles: () => calls.add('files'),
                onMessage: () => calls.add('message'),
                onFullscreen: () => calls.add('full'),
                onEnd: () => calls.add('end'))),
        const Size(860, 44));
    await draw('4-session');
    for (final b in [
      'Autre écran',
      'Envoyer un fichier',
      'Écrire un message',
      'Plein écran',
      'Terminer'
    ]) {
      await t.tap(find.text(b));
    }
    expect(calls, ['screen', 'files', 'message', 'full', 'end']);
  });
}
