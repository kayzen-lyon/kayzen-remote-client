// Kayzen Remote, a program derived from RustDesk. Copyright (C) 2026 Kayzen Lyon.
// Distributed under the GNU Affero General Public License v3.0, like the rest of this repository.
//
// Connects the first screen (`views.dart`) to the engine.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/kayzen/views.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

/// The other person always has to click on "Accept".
const kKayzenLogin = 'request-approval';

final _incoming = ValueNotifier<String?>(null);

/// Opens a `kayzenremote://` link: shows the first window with the number filled in.
/// False when it holds no number.
bool openKayzenLink(String? link) {
  final number = numberOfLink(link ?? '');
  if (number == null) return false;
  _incoming.value = number;
  return true;
}

class KayzenHome extends StatefulWidget {
  const KayzenHome({super.key});

  @override
  State<KayzenHome> createState() => _KayzenHomeState();
}

class _KayzenHomeState extends State<KayzenHome> {
  static const _peersEvent = 'load_recent_peers';

  Timer? _timer;
  late final AppLifecycleListener _lifecycle;
  String? _copied;
  List<(String, String)> _recent = const [];

  @override
  void initState() {
    super.initState();
    _timer = periodic_immediate(const Duration(seconds: 1), _updateStatus);
    platformFFI.registerEventHandler(_peersEvent, 'kayzen', _showRecent);
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    _refresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    platformFFI.unregisterEventHandler(_peersEvent, 'kayzen');
    super.dispose();
  }

  /// Each time the window comes to the front: people already helped, number just copied.
  Future<void> _refresh() async {
    bind.mainLoadRecentPeers();
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    if (mounted) setState(() => _copied = findNumber(text));
  }

  Future<void> _showRecent(Map<String, dynamic> event) async {
    final peers = event['peers'] as String? ?? '';
    if (peers.isEmpty || !mounted) return;
    setState(() => _recent = [
          for (final p in jsonDecode(peers) as List)
            if (isKayzenNumber(p['id']))
              (
                p['id'] as String,
                [p['username'], p['hostname'], formatNumber(p['id'])]
                    .firstWhere((s) => s != null && s != '') as String
              )
        ].take(2).toList());
  }

  void _send(String number, String start) =>
      launchUrl(Uri.parse('$start${Uri.encodeComponent(messageOf(number))}'));

  Future<void> _updateStatus() async {
    final status = jsonDecode(await bind.mainGetConnectStatus());
    stateGlobal.svcStatus.value = switch (status['status_num']) {
      0 => SvcStatus.connecting,
      1 => SvcStatus.ready,
      _ => SvcStatus.notReady,
    };
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: gFFI.serverModel.serverId,
      builder: (context, id, _) {
        final mine = id.text.replaceAll(' ', '');
        return Obx(() => KzHomeView(
            number: mine,
            online: switch (stateGlobal.svcStatus.value) {
              SvcStatus.ready => true,
              SvcStatus.connecting => null,
              SvcStatus.notReady => false,
            },
            copied: _copied == mine ? null : _copied,
            recent: _recent,
            incoming: _incoming,
            onConnect: (number) =>
                connect(context, number, loginMethod: kKayzenLogin),
            onEmail: () => _send(
                mine,
                'mailto:?subject=${Uri.encodeComponent(kz("Besoin d'aide sur mon ordinateur", 'I need help with my computer'))}&body='),
            onWhatsApp: () => _send(mine, 'https://wa.me/?text='),
            onLicences: () => launchUrl(Uri.parse(Kz.source))));
      },
    );
  }
}

class KayzenStatus extends StatelessWidget {
  const KayzenStatus({super.key});

  @override
  Widget build(BuildContext context) => Obx(() => Padding(
        padding: const EdgeInsets.only(right: 14),
        child: stateGlobal.svcStatus.value == SvcStatus.ready
            ? Text(kz('Prêt', 'Ready'),
                style: const TextStyle(fontSize: 14, color: Kz.ok))
            : const SizedBox.shrink(),
      ));
}
