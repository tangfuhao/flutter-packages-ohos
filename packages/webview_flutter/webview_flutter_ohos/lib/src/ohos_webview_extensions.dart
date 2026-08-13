// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

/// A script that ArkWeb evaluates before page JavaScript runs.
@immutable
final class OhosDocumentStartScript {
  /// Creates a document-start script.
  ///
  /// [allowedOriginRules] uses ArkWeb `ScriptItem.scriptRules` syntax. An
  /// empty list is rejected rather than silently widening script access.
  const OhosDocumentStartScript({
    required this.source,
    required this.allowedOriginRules,
    this.mainFrameOnly = true,
  });

  /// JavaScript source.
  final String source;

  /// ArkWeb URL matching rules that are permitted to receive this script.
  final List<String> allowedOriginRules;

  /// Whether the source is guarded so that it runs only in the top frame.
  ///
  /// ArkWeb's API 12 `javaScriptOnDocumentStart` applies to every matching
  /// document and has no main-frame flag. The plugin implements this option by
  /// wrapping the source with a `globalThis === globalThis.top` guard.
  final bool mainFrameOnly;
}

/// Configuration for an OHOS viewport snapshot.
@immutable
final class OhosWebViewSnapshotConfig {
  /// Creates snapshot configuration.
  const OhosWebViewSnapshotConfig({this.rect, this.targetWidth});

  /// Optional crop in Flutter logical pixels relative to the WebView viewport.
  final Rect? rect;

  /// Optional PNG output width in physical pixels, preserving aspect ratio.
  final int? targetWidth;
}

/// A request from JavaScript to open a new browsing context.
@immutable
final class OhosCreateWindowRequest {
  /// Creates a new-window request.
  const OhosCreateWindowRequest({
    required this.url,
    required this.isUserGesture,
    required this.isDialog,
  });

  /// ArkWeb's target URL. It may be empty for an initially blank popup.
  final String url;

  /// Whether ArkWeb reports that a user gesture initiated the request.
  final bool isUserGesture;

  /// Whether the page requested dialog-style presentation.
  final bool isDialog;
}

/// OHOS-specific operations transported outside the generated CPF bindings.
///
/// The CPF source tag ships generated Pigeon Dart/ArkTS files without the
/// corresponding OHOS Pigeon input. This isolated channel prevents hand edits
/// to generated files that cannot be reproduced from the repository.
class OhosWebViewExtensions {
  OhosWebViewExtensions._();

  /// The channel used by the isolated OHOS host-capability protocol.
  static const String channelName =
      'plugins.flutter.io/webview_ohos/extensions';

  static const MethodChannel _channel = MethodChannel(channelName);
  static final Map<
    int,
    FutureOr<NavigationDecision> Function(OhosCreateWindowRequest)
  >
  _createWindowCallbacks =
      <int, FutureOr<NavigationDecision> Function(OhosCreateWindowRequest)>{};
  static bool _handlerInstalled = false;

  /// The channel exposed to plugin unit tests.
  @visibleForTesting
  static MethodChannel get channel => _channel;

  /// Configures document-start scripts for [instanceId].
  static Future<void> setDocumentStartJavaScripts({
    required int instanceId,
    required List<OhosDocumentStartScript> scripts,
  }) {
    for (final script in scripts) {
      if (script.source.isEmpty) {
        throw ArgumentError.value(
          script.source,
          'scripts.source',
          'must not be empty',
        );
      }
      if (script.allowedOriginRules.isEmpty) {
        throw ArgumentError.value(
          script.allowedOriginRules,
          'scripts.allowedOriginRules',
          'must not be empty',
        );
      }
    }
    return _channel
        .invokeMethod<void>('setDocumentStartJavaScripts', <String, Object>{
          'instanceId': instanceId,
          'sources': scripts
              .map((OhosDocumentStartScript item) => item.source)
              .toList(),
          'allowedOriginRules': scripts
              .map((OhosDocumentStartScript item) => item.allowedOriginRules)
              .toList(),
          'mainFrameOnly': scripts
              .map((OhosDocumentStartScript item) => item.mainFrameOnly)
              .toList(),
        });
  }

  /// Captures a PNG snapshot from the WebView identified by [instanceId].
  static Future<Uint8List?> takeSnapshot({
    required int instanceId,
    required OhosWebViewSnapshotConfig config,
  }) {
    final Rect? rect = config.rect;
    return _channel.invokeMethod<Uint8List>('takeSnapshot', <String, Object?>{
      'instanceId': instanceId,
      'rectX': rect?.left,
      'rectY': rect?.top,
      'rectWidth': rect?.width,
      'rectHeight': rect?.height,
      'targetWidth': config.targetWidth,
    });
  }

  /// Sets the callback that handles new-window requests for [instanceId].
  static void setOnCreateWindow({
    required int instanceId,
    required FutureOr<NavigationDecision> Function(OhosCreateWindowRequest)?
    callback,
  }) {
    if (callback == null) {
      _createWindowCallbacks.remove(instanceId);
    } else {
      _createWindowCallbacks[instanceId] = callback;
    }
    if (!_handlerInstalled) {
      _channel.setMethodCallHandler(_handleMethodCall);
      _handlerInstalled = true;
    }
  }

  static Future<bool> _handleMethodCall(MethodCall call) async {
    if (call.method != 'onCreateWindow') {
      throw MissingPluginException(
        'Unknown OHOS WebView extension: ${call.method}',
      );
    }
    final arguments = call.arguments as Map<Object?, Object?>;
    final instanceId = arguments['instanceId']! as int;
    final FutureOr<NavigationDecision> Function(OhosCreateWindowRequest)?
    callback = _createWindowCallbacks[instanceId];
    if (callback == null) {
      return false;
    }
    final NavigationDecision decision = await callback(
      OhosCreateWindowRequest(
        url: (arguments['url'] as String?) ?? '',
        isUserGesture: (arguments['isUserGesture'] as bool?) ?? false,
        isDialog: (arguments['isDialog'] as bool?) ?? false,
      ),
    );
    return decision == NavigationDecision.navigate;
  }

  /// Clears callbacks and channel handlers installed by plugin unit tests.
  @visibleForTesting
  static void resetForTesting() {
    _createWindowCallbacks.clear();
    _handlerInstalled = false;
    _channel.setMethodCallHandler(null);
  }
}
