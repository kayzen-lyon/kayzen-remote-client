// Kayzen Remote, a program derived from RustDesk. Copyright (C) 2026 Kayzen Lyon.
// Distributed under the GNU Affero General Public License v3.0, like the rest of this repository.
//
// The screens of Kayzen Remote. They know nothing of the engine: `glue.dart` connects them.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

class Kz {
  static const action = Color(0xFFB7481F);
  static const navy = Color(0xFF1F3B61);
  static const navyDeep = Color(0xFF132944);
  static const gold = Color(0xFFF3BD49);
  static const text = Color(0xFF1F2937);
  static const muted = Color(0xFF586474);
  static const onNavy = Color(0xFFC9D6E6);
  static const quiet = Color(0xFFF2F5F7);
  static const line = Color(0xFF7D8CA1);
  static const ok = Color(0xFF047756);
  static const focus = Color(0xFF2F94C6);
  static const error = Color(0xFFB81E1E);

  static const homeSize = Size(900, 560);
  static const website = 'https://remote.kayzen-lyon.com';
  static const source = 'https://github.com/kayzen-lyon/kayzen-remote-client';
}

bool kzFrench = Platform.localeName.toLowerCase().startsWith('fr');
String kz(String fr, String en) => kzFrench ? fr : en;

const _title = TextStyle(
    fontFamily: 'Outfit', fontWeight: FontWeight.w700, color: Kz.navy);

/// Same rule as `src/kayzen.rs`.
bool isKayzenNumber(String s) {
  final digits = s.replaceAll(' ', '');
  return RegExp(r'^[6-9]\d{8}$').hasMatch(digits) &&
      int.parse(digits) % 97 == 1;
}

String formatNumber(String s) =>
    s.replaceAllMapped(RegExp(r'\d{3}(?=\d)'), (m) => '${m[0]} ');

/// The number inside a copied message or link, if there is one.
String? findNumber(String s) {
  for (final m in RegExp(r'(?<!\d)[6-9]\d{2}[ \u00a0]?\d{3}[ \u00a0]?\d{3}(?!\d)')
      .allMatches(s)) {
    final digits = m[0]!.replaceAll(RegExp(r'\D'), '');
    if (isKayzenNumber(digits)) return digits;
  }
  return null;
}

/// The number of a `kayzenremote://` link. Such a link comes from a web page:
/// nothing else in it is ever used.
String? numberOfLink(String link) {
  final number =
      RegExp(r'^kayzenremote:/*(\d{9})/?$').firstMatch(link.trim())?[1];
  return number != null && isKayzenNumber(number) ? number : null;
}

/// Page that sends the number, or opens the program with it. What follows `#` stays in the browser.
String linkOf(String number) => '${Kz.website}/n#$number';

String messageOf(String number) => kz(
    "Bonjour, pouvez-vous m'aider sur mon ordinateur ?\n"
        'Mon numéro Kayzen Remote : ${formatNumber(number)}\n'
        'Ouvrez ce lien : ${linkOf(number)}',
    'Hello, can you help me with my computer?\n'
        'My Kayzen Remote number: ${formatNumber(number)}\n'
        'Open this link: ${linkOf(number)}');

/// Plain words for what ended a connection: title and text. null: show the original message.
(String, String)? plainProblem(String text) {
  if (text.contains('Closed manually by the peer')) {
    return (
      kz("C'est terminé", 'It is over'),
      kz("La personne a refusé ou arrêté l'aide. Voyez avec elle avant de recommencer.",
          'The person refused or stopped the help. Check with them before trying again.')
    );
  }
  if (text.contains('Remote desktop is offline') ||
      text.contains('ID does not exist')) {
    return (
      kz('Ordinateur introuvable', 'Computer not found'),
      kz('Vérifiez que Kayzen Remote est ouvert sur son écran, puis relisez le numéro ensemble.',
          'Check that Kayzen Remote is open on their screen, then read the number together.')
    );
  }
  return null;
}

class _NumberFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    String digits(String s) => s.replaceAll(RegExp(r'\D'), '');
    // A whole message or link was pasted: keep the number in it.
    final found = newValue.text.length > 11 ? findNumber(newValue.text) : null;
    if (found != null) {
      final text = formatNumber(found);
      return TextEditingValue(
          text: text, selection: TextSelection.collapsed(offset: text.length));
    }
    var all = digits(newValue.text);
    if (all.length > 9) all = all.substring(0, 9);
    final end = newValue.selection.end.clamp(0, newValue.text.length);
    var before = digits(newValue.text.substring(0, end)).length;
    if (before > all.length) before = all.length;
    final text = formatNumber(all);
    var offset = 0;
    for (var seen = 0; offset < text.length && seen < before; offset++) {
      if (text[offset] != ' ') seen++;
    }
    return TextEditingValue(
        text: text, selection: TextSelection.collapsed(offset: offset));
  }
}

enum KzTone { action, quiet, onNavy }

class KzButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final KzTone tone;
  final double height;
  final double fontSize;

  const KzButton(this.label,
      {super.key,
      required this.onPressed,
      this.tone = KzTone.quiet,
      this.height = 52,
      this.fontSize = 18});

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (tone) {
      KzTone.action => (Kz.action, Colors.white),
      KzTone.quiet => (Kz.quiet, Kz.navy),
      KzTone.onNavy => (const Color(0x26FFFFFF), Colors.white),
    };
    return TextButton(
      onPressed: onPressed,
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.disabled)
                ? background.withOpacity(background.opacity / 2)
                : background),
        foregroundColor: WidgetStatePropertyAll(foreground),
        overlayColor: WidgetStatePropertyAll(tone == KzTone.quiet
            ? const Color(0x141F3B61)
            : const Color(0x26000000)),
        minimumSize: WidgetStatePropertyAll(Size(0, height)),
        padding: WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: height * .45)),
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        side: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.focused)
                ? const BorderSide(color: Kz.focus, width: 3)
                : BorderSide.none),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
        textStyle: WidgetStatePropertyAll(TextStyle(
            fontFamily: 'Outfit',
            fontWeight: FontWeight.w700,
            fontSize: fontSize)),
      ),
      child: Text(label,
          maxLines: 1, softWrap: false, overflow: TextOverflow.ellipsis),
    );
  }
}

/// First screen: my number on the left, the other person's number on the right.
class KzHomeView extends StatefulWidget {
  final String number;

  /// null while connecting to the server.
  final bool? online;

  /// A number that was copied, offered in one click.
  final String? copied;

  /// People already helped: number and name, the last one first.
  final List<(String, String)> recent;

  /// Number that arrives from a link.
  final ValueNotifier<String?>? incoming;
  final void Function(String number) onConnect;
  final VoidCallback onEmail;
  final VoidCallback onWhatsApp;
  final VoidCallback onLicences;

  const KzHomeView(
      {super.key,
      required this.number,
      required this.online,
      this.copied,
      this.recent = const [],
      this.incoming,
      required this.onConnect,
      required this.onEmail,
      required this.onWhatsApp,
      required this.onLicences});

  @override
  State<KzHomeView> createState() => _KzHomeViewState();
}

class _KzHomeViewState extends State<KzHomeView> {
  final _field = TextEditingController();
  final _focus = FocusNode();
  String? _error;
  bool _copied = false;

  @override
  void initState() {
    super.initState();
    widget.incoming?.addListener(_receiveLink);
    _receiveLink();
  }

  void _receiveLink() {
    final number = widget.incoming?.value;
    if (number == null) return;
    widget.incoming!.value = null;
    _fill(number);
  }

  /// Puts a number in the field. The person still clicks on "Connect".
  void _fill(String number) {
    _field.text = formatNumber(number);
    _field.selection = TextSelection.collapsed(offset: _field.text.length);
    if (mounted) setState(() => _error = null);
    _focus.requestFocus();
  }

  @override
  void dispose() {
    widget.incoming?.removeListener(_receiveLink);
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _connect() {
    final number = _field.text.replaceAll(' ', '');
    String? error;
    if (number.length != 9) {
      error = kz('Le numéro comporte 9 chiffres.', 'The number has 9 digits.');
    } else if (number == widget.number) {
      error = kz("C'est votre propre numéro. Demandez-lui le sien.",
          'This is your own number. Ask for theirs.');
    } else if (!isKayzenNumber(number)) {
      error = kz('Ce numéro ne va pas. Relisez-le avec la personne.',
          'This number is not right. Check it with the person.');
    }
    setState(() => _error = error);
    if (error == null) {
      widget.onConnect(number);
    } else {
      _focus.requestFocus();
    }
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: formatNumber(widget.number)));
    if (!mounted) return;
    setState(() => _copied = true);
    await Future.delayed(const Duration(seconds: 3));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(child: _receive()),
      Expanded(child: _help()),
    ]);
  }

  Widget _receive() {
    final ready = widget.online == true && widget.number.isNotEmpty;
    return Container(
      color: Kz.navyDeep,
      padding: const EdgeInsets.fromLTRB(34, 34, 34, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(kz("Recevoir de l'aide", 'Get help'),
            style: _title.copyWith(fontSize: 25, color: Colors.white)),
        const SizedBox(height: 4),
        Text(
            kz('Donnez ce numéro à la personne qui vous aide.',
                'Give this number to the person helping you.'),
            style: const TextStyle(fontSize: 16, color: Kz.onNavy)),
        const SizedBox(height: 20),
        SizedBox(
          height: 56,
          child: ready
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: SelectableText(formatNumber(widget.number),
                      maxLines: 1,
                      style: _title.copyWith(
                          fontSize: 48,
                          height: 1.1,
                          color: Kz.gold,
                          fontFeatures: const [FontFeature.tabularFigures()])),
                )
              : Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                      widget.online == false
                          ? kz('Pas de connexion. Vérifiez internet.',
                              'No connection. Check your internet.')
                          : kz('Connexion en cours…', 'Connecting…'),
                      style: const TextStyle(fontSize: 18, color: Colors.white)),
                ),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (label, onPressed) in [
            (
              _copied
                  ? kz('Numéro copié', 'Number copied')
                  : kz('Copier le numéro', 'Copy the number'),
              _copy
            ),
            ('E-mail', widget.onEmail),
            ('WhatsApp', widget.onWhatsApp),
          ])
            KzButton(label,
                onPressed: ready ? onPressed : null,
                tone: KzTone.onNavy,
                height: 44,
                fontSize: 14),
        ]),
        const Spacer(),
        if (ready)
          Row(children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: QrImageView(
                data: linkOf(widget.number),
                size: 120,
                padding: EdgeInsets.zero,
                semanticsLabel: kz('Code à scanner avec votre téléphone',
                    'Code to scan with your phone'),
                eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square, color: Kz.navyDeep),
                dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: Kz.navyDeep),
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(kz('Avec votre téléphone', 'With your phone'),
                        style: _title.copyWith(
                            fontSize: 17, color: Colors.white)),
                    const SizedBox(height: 4),
                    Text(
                        kz('Scannez ce code pour envoyer le numéro par message.',
                            'Scan this code to send the number in a message.'),
                        style: const TextStyle(
                            fontSize: 15, height: 1.45, color: Kz.onNavy)),
                  ]),
            ),
          ]),
        const Spacer(),
        Text(
            kz('Personne ne peut entrer sans votre accord.',
                'Nobody can get in without your consent.'),
            style: const TextStyle(fontSize: 15, color: Kz.onNavy)),
      ]),
    );
  }

  Widget _help() {
    final copied =
        widget.copied == _field.text.replaceAll(' ', '') ? null : widget.copied;
    OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c, width: w));
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(34, 34, 34, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(kz("Aider quelqu'un", 'Help someone'),
            style: _title.copyWith(fontSize: 25)),
        const SizedBox(height: 4),
        Text(kz('Demandez-lui son numéro.', 'Ask for their number.'),
            style: const TextStyle(fontSize: 16, color: Kz.muted)),
        const SizedBox(height: 16),
        SizedBox(
          height: 44,
          child: Row(children: [
            Text(kz('Son numéro', 'Their number'),
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700, color: Kz.text)),
            const Spacer(),
            if (copied != null)
              KzButton(
                  kz('Coller ${formatNumber(copied)}',
                      'Paste ${formatNumber(copied)}'),
                  onPressed: () => _fill(copied),
                  height: 40,
                  fontSize: 14),
          ]),
        ),
        const SizedBox(height: 4),
        Semantics(
          label: kz('Son numéro, 9 chiffres', 'Their number, 9 digits'),
          child: TextField(
            controller: _field,
            focusNode: _focus,
            keyboardType: TextInputType.number,
            inputFormatters: [_NumberFormatter()],
            onSubmitted: (_) => _connect(),
            onChanged: (_) => setState(() => _error = null),
            cursorColor: Kz.navy,
            style: _title.copyWith(
                fontSize: 27,
                fontFeatures: const [FontFeature.tabularFigures()]),
            decoration: InputDecoration(
              hintText: '000 000 000',
              hintStyle:
                  const TextStyle(fontSize: 25, color: Color(0xFF6B7788)),
              filled: true,
              fillColor: Colors.white,
              hoverColor: Colors.white,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
              enabledBorder: border(_error == null ? Kz.line : Kz.error, 2),
              focusedBorder: border(_error == null ? Kz.focus : Kz.error, 3),
            ),
          ),
        ),
        const SizedBox(height: 14),
        KzButton(kz('Se connecter', 'Connect'),
            onPressed: widget.online == true ? _connect : null,
            tone: KzTone.action,
            height: 56,
            fontSize: 19),
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(_error ?? '',
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700, color: Kz.error)),
        ),
        const Spacer(),
        if (widget.recent.isNotEmpty) ...[
          Text(kz('Déjà aidés', 'Already helped'),
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700, color: Kz.text)),
          const SizedBox(height: 8),
          Row(children: [
            for (final (number, name) in widget.recent)
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Tooltip(
                    message: formatNumber(number),
                    child: KzButton(name,
                        onPressed: widget.online == true
                            ? () => widget.onConnect(number)
                            : null,
                        height: 44,
                        fontSize: 15),
                  ),
                ),
              ),
          ]),
          const Spacer(),
        ],
        Align(
          alignment: Alignment.centerRight,
          child: InkWell(
            onTap: widget.onLicences,
            child: Text(
                kz('Fondé sur RustDesk. Code source et licences',
                    'Based on RustDesk. Source code and licences'),
                style: const TextStyle(
                    fontSize: 13,
                    color: Kz.muted,
                    decoration: TextDecoration.underline)),
          ),
        ),
      ]),
    );
  }
}

/// Centred title, explanation and buttons: waiting, consent, end.
class KzMessage extends StatelessWidget {
  final String title;
  final String text;
  final String? note;
  final bool waiting;
  final List<Widget> actions;
  final double titleSize;

  const KzMessage(
      {super.key,
      required this.title,
      required this.text,
      this.note,
      this.waiting = false,
      this.actions = const [],
      this.titleSize = 25});

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (waiting)
        const Padding(
          padding: EdgeInsets.only(bottom: 18),
          child: SizedBox.square(
              dimension: 44,
              child: CircularProgressIndicator(
                  strokeWidth: 5,
                  color: Kz.action,
                  backgroundColor: Color(0xFFE6ECF4))),
        ),
      Text(title,
          textAlign: TextAlign.center,
          style: _title.copyWith(fontSize: titleSize, height: 1.2)),
      const SizedBox(height: 12),
      Text(text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, height: 1.5, color: Kz.muted)),
      if (note != null) ...[
        const SizedBox(height: 12),
        Text(note!,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 16,
                height: 1.5,
                fontWeight: FontWeight.w700,
                color: Kz.text)),
      ],
      if (actions.isNotEmpty) ...[
        const SizedBox(height: 26),
        Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: actions),
      ],
    ]);
  }
}

class KzWaitingView extends StatelessWidget {
  final VoidCallback onCancel;
  const KzWaitingView({super.key, required this.onCancel});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(12),
        child: KzMessage(
          waiting: true,
          titleSize: 28,
          title: kz('En attente de son accord', 'Waiting for their consent'),
          text: kz(
              'La personne doit cliquer sur « Accepter » sur son écran.',
              'The person must click "Accept" on their screen.'),
          actions: [KzButton(kz('Annuler', 'Cancel'), onPressed: onCancel)],
        ),
      );
}

enum KzVisit { asking, inProgress, ended }

/// What the helped person sees: the request, then the visit in progress, then its end.
class KzVisitView extends StatelessWidget {
  final String name;
  final KzVisit state;
  final bool files;
  final bool unread;
  final VoidCallback onAccept;
  final VoidCallback onStop;
  final VoidCallback onMessage;
  final VoidCallback onClose;

  /// Lets the helper use the security windows of Windows. null: already allowed, or impossible.
  final VoidCallback? onAdmin;

  const KzVisitView(
      {super.key,
      required this.name,
      required this.state,
      required this.files,
      this.unread = false,
      required this.onAccept,
      required this.onStop,
      required this.onMessage,
      required this.onClose,
      this.onAdmin});

  @override
  Widget build(BuildContext context) {
    final KzMessage message;
    switch (state) {
      case KzVisit.asking:
        message = KzMessage(
          title: files
              ? kz('$name veut échanger des fichiers',
                  '$name wants to exchange files')
              : kz('$name veut vous aider', '$name wants to help you'),
          text: files
              ? kz(
                  'Cette personne pourra voir vos fichiers, en copier et en ajouter. Vous pourrez arrêter à tout moment.',
                  'This person will be able to see your files, copy some and add some. You can stop at any time.')
              : kz(
                  'Cette personne verra votre écran et pourra utiliser votre souris et votre clavier. Vous pourrez arrêter à tout moment.',
                  'This person will see your screen and can use your mouse and keyboard. You can stop at any time.'),
          note: kz("N'acceptez que si vous connaissez cette personne.",
              'Accept only if you know this person.'),
          actions: [
            KzButton(kz('Refuser', 'Refuse'), onPressed: onStop),
            KzButton(kz('Accepter', 'Accept'),
                onPressed: onAccept, tone: KzTone.action),
          ],
        );
      case KzVisit.inProgress:
        message = KzMessage(
          title: files
              ? kz('$name a accès à vos fichiers',
                  '$name has access to your files')
              : kz('$name voit votre écran', '$name can see your screen'),
          text: kz('Vous gardez la main. Un clic suffit pour arrêter.',
              'You stay in charge. One click is enough to stop.'),
          actions: [
            if (!files)
              KzButton(
                  unread
                      ? kz('Lire son message', 'Read their message')
                      : kz('Écrire un message', 'Write a message'),
                  onPressed: onMessage),
            KzButton(kz('Arrêter', 'Stop'),
                onPressed: onStop, tone: KzTone.action),
            if (!files && onAdmin != null)
              KzButton(
                  kz('Autoriser les fenêtres de sécurité',
                      'Allow security windows'),
                  onPressed: onAdmin,
                  height: 44,
                  fontSize: 15),
          ],
        );
      case KzVisit.ended:
        message = KzMessage(
          title: kz("C'est terminé", 'It is over'),
          text: kz("$name n'a plus accès à votre ordinateur.",
              '$name no longer has access to your computer.'),
          actions: [
            KzButton(kz('Fermer', 'Close'),
                onPressed: onClose, tone: KzTone.action)
          ],
        );
    }
    return Container(
      color: Colors.white,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: SingleChildScrollView(child: message),
    );
  }
}

/// The buttons of a session, in the title bar, or over the picture in full screen.
class KzSessionBar extends StatelessWidget {
  final bool connected;
  final bool fullscreen;
  final VoidCallback? onNextScreen;
  final VoidCallback onFiles;
  final VoidCallback onMessage;
  final VoidCallback onFullscreen;
  final VoidCallback onEnd;

  const KzSessionBar(
      {super.key,
      required this.connected,
      this.fullscreen = false,
      this.onNextScreen,
      required this.onFiles,
      required this.onMessage,
      required this.onFullscreen,
      required this.onEnd});

  @override
  Widget build(BuildContext context) {
    Widget button(String label, VoidCallback onPressed,
            [KzTone tone = KzTone.quiet]) =>
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: KzButton(label,
              onPressed: onPressed, tone: tone, height: 32, fontSize: 14),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (connected) ...[
        if (onNextScreen != null)
          button(kz('Autre écran', 'Other screen'), onNextScreen!),
        button(kz('Envoyer un fichier', 'Send a file'), onFiles),
        button(kz('Écrire un message', 'Write a message'), onMessage),
        button(
            fullscreen
                ? kz('Quitter le plein écran', 'Leave full screen')
                : kz('Plein écran', 'Full screen'),
            onFullscreen),
      ],
      button(kz('Terminer', 'End'), onEnd, KzTone.action),
    ]);
  }
}
