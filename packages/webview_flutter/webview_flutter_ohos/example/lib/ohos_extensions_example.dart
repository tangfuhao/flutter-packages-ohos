// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:webview_flutter_ohos/webview_flutter_ohos.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

/// Demonstrates configuring OHOS host capabilities before ArkWeb is attached.
class OhosExtensionsExample extends StatefulWidget {
  /// Creates the OHOS extension demonstration.
  const OhosExtensionsExample({super.key});

  @override
  State<OhosExtensionsExample> createState() => _OhosExtensionsExampleState();
}

class _OhosExtensionsExampleState extends State<OhosExtensionsExample> {
  late final OhosWebViewController _controller = OhosWebViewController(
    OhosWebViewControllerCreationParams(),
  );
  late final Future<void> _configuration = _configure();
  bool _loadScheduled = false;

  Future<void> _configure() async {
    await _controller.setDocumentStartJavaScripts(
      const <OhosDocumentStartScript>[
        OhosDocumentStartScript(
          source: 'window.hostWasReadyAtDocumentStart = true;',
          allowedOriginRules: <String>['*'],
        ),
      ],
    );
    _controller.setOnCreateWindow((OhosCreateWindowRequest request) {
      debugPrint('Blocked new browsing context for ${request.url}');
      return NavigationDecision.prevent;
    });
  }

  @override
  void dispose() {
    _controller.setOnCreateWindow(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('OHOS WebView extensions'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Snapshot viewport',
            onPressed: () async {
              final Uint8List? bytes = await _controller.takeSnapshot(
                const OhosWebViewSnapshotConfig(targetWidth: 600),
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('${bytes?.length ?? 0} PNG bytes')),
                );
              }
            },
            icon: const Icon(Icons.camera_alt),
          ),
        ],
      ),
      body: FutureBuilder<void>(
        future: _configuration,
        builder: (BuildContext context, AsyncSnapshot<void> snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text('Configuration failed: ${snapshot.error}'),
            );
          }
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!_loadScheduled) {
            _loadScheduled = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                unawaited(
                  _controller.loadHtmlString(
                    // ignore: missing_whitespace_between_adjacent_strings
                    '<a target="_blank" href="https://flutter.dev">'
                    'new window</a>',
                  ),
                );
              }
            });
          }
          return PlatformWebViewWidget(
            PlatformWebViewWidgetCreationParams(controller: _controller),
          ).build(context);
        },
      ),
    );
  }
}
