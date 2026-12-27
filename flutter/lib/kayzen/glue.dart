// Kayzen Remote, a program derived from RustDesk. Copyright (C) 2026 Kayzen Lyon.
// Distributed under the GNU Affero General Public License v3.0, like the rest of this repository.
//
// Connects the first screen (`views.dart`) to the engine.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/kayzen/views.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

/// The other person always has to click on "Accept".
const kKayzenLogin = 'request-approval';

class KayzenHome extends StatefulWidget {
  const KayzenHome({super.key});

  @override
  State<KayzenHome> createState() => _KayzenHomeState();
}

class _KayzenHomeState extends State<KayzenHome> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = periodic_immediate(const Duration(seconds: 1), _updateStatus);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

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
      builder: (context, id, _) => Obx(() => KzHomeView(
            number: id.text.replaceAll(' ', ''),
            online: switch (stateGlobal.svcStatus.value) {
              SvcStatus.ready => true,
              SvcStatus.connecting => null,
              SvcStatus.notReady => false,
            },
            onConnect: (number) =>
                connect(context, number, loginMethod: kKayzenLogin),
            onLicences: () => launchUrl(Uri.parse(Kz.source)),
          )),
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
