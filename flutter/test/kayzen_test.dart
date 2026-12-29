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
          {bool? online = true,
          void Function(String)? onConnect,
          String? copied,
          List<(String, String)> recent = const [],
          ValueNotifier<String?>? incoming,
          VoidCallback? onEmail,
          VoidCallback? onWhatsApp}) =>
      KzHomeView(
          number: mine,
          online: online,
          copied: copied,
          recent: recent,
          incoming: incoming,
          onConnect: onConnect ?? (_) {},
          onEmail: onEmail ?? () {},
          onWhatsApp: onWhatsApp ?? () {},
          onLicences: () {});

  test('numbers', () {
    expect(isKayzenNumber(mine), isTrue);
    expect(isKayzenNumber(formatNumber(other)), isTrue);
    for (final bad in ['', '387460502', '600000001', '1234567890', 'abc']) {
      expect(isKayzenNumber(bad), isFalse, reason: bad);
    }
    expect(formatNumber('123456789'), '123 456 789');
  });

  test('numbers in messages and links', () {
    expect(findNumber(messageOf(other)), other);
    expect(findNumber(linkOf(other)), other);
    expect(findNumber('Tel. 06 12 34 56 78, 700000000'), isNull);
    expect(numberOfLink('kayzenremote://$other'), other);
    expect(numberOfLink('kayzenremote://$other/'), other);
    for (final bad in [
      '',
      'kayzenremote://700000000',
      'kayzenremote://$other?password=x',
      'kayzenremote://file-transfer/$other',
      'rustdesk://$other',
    ]) {
      expect(numberOfLink(bad), isNull, reason: bad);
    }
  });

  test('plain words for the end of a connection', () {
    expect(plainProblem('Closed manually by the peer')!.$1, "C'est terminé");
    expect(plainProblem('Remote desktop is offline')!.$1,
        'Ordinateur introuvable');
    expect(plainProblem('Timeout'), isNull);
  });

  for (final french in [true, false]) {
    testWidgets('home, french: $french', (t) async {
      kzFrench = french;
      addTearDown(() => kzFrench = true);
      await show(t, home(), const Size(900, 516));
      await draw(french ? '1-home' : '1-home-en');
    });
  }

  testWidgets('home without connection', (t) async {
    String? called;
    await show(t, home(online: false, onConnect: (n) => called = n),
        const Size(900, 516));
    expect(find.text('600 000 000'), findsNothing);
    await t.tap(find.text('Se connecter'));
    expect(called, isNull);
    await draw('1-home-offline');
  });

  testWidgets('only a right number connects', (t) async {
    String? called;
    await show(
        t, home(onConnect: (n) => called = n), const Size(900, 516));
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

  testWidgets('one click: send, paste, already helped, link', (t) async {
    final calls = <String>[];
    final incoming = ValueNotifier<String?>(null);
    await show(
        t,
        home(
            onConnect: calls.add,
            copied: other,
            recent: [(mine, 'Marie'), (other, 'Ordinateur-de-Jean-Christophe')],
            incoming: incoming,
            onEmail: () => calls.add('mail'),
            onWhatsApp: () => calls.add('whatsapp')),
        const Size(900, 516));
    await draw('1-home-recent');
    await t.tap(find.text('E-mail'));
    await t.tap(find.text('WhatsApp'));
    await t.tap(find.text('Marie'));
    expect(calls, ['mail', 'whatsapp', mine]);

    final paste = 'Coller ${formatNumber(other)}';
    await t.tap(find.text(paste));
    await t.pump();
    expect(find.text(paste), findsNothing);
    await t.tap(find.text('Se connecter'));
    expect(calls.last, other);

    final third = '${97 * 9000000 + 1}';
    incoming.value = third;
    await t.pump();
    expect(find.text(formatNumber(third)), findsOneWidget);
    expect(incoming.value, isNull);
    expect(calls.length, 4, reason: 'a link never connects by itself');
  });

  testWidgets('a pasted message fills in the number', (t) async {
    await show(t, home(), const Size(900, 516));
    await t.enterText(find.byType(TextField), 'Le 12 : ${messageOf(other)}');
    await t.pump();
    expect(find.text(formatNumber(other)), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('security windows', (t) async {
    var allowed = false;
    await show(
        t,
        KzVisitView(
            name: 'Kayzen Lyon',
            state: KzVisit.inProgress,
            files: false,
            onAccept: () {},
            onStop: () {},
            onMessage: () {},
            onClose: () {},
            onAdmin: () => allowed = true),
        const Size(396, 442));
    await draw('3-visit-inProgress-admin');
    await t.tap(find.text('Autoriser les fenêtres de sécurité'));
    expect(allowed, isTrue);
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
