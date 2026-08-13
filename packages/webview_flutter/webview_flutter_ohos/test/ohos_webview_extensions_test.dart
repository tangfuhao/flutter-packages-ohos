// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webview_flutter_ohos/src/ohos_webview_extensions.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final TestDefaultBinaryMessenger messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    OhosWebViewExtensions.resetForTesting();
    messenger.setMockMethodCallHandler(OhosWebViewExtensions.channel, null);
  });

  test('serializes document-start scripts without widening origins', () async {
    late MethodCall recordedCall;
    messenger.setMockMethodCallHandler(OhosWebViewExtensions.channel, (
      MethodCall call,
    ) async {
      recordedCall = call;
      return null;
    });

    await OhosWebViewExtensions.setDocumentStartJavaScripts(
      instanceId: 17,
      scripts: const <OhosDocumentStartScript>[
        OhosDocumentStartScript(
          source: 'window.injected = true;',
          allowedOriginRules: <String>['https://example.com/*'],
        ),
      ],
    );

    expect(recordedCall.method, 'setDocumentStartJavaScripts');
    expect(recordedCall.arguments, <String, Object>{
      'instanceId': 17,
      'sources': <String>['window.injected = true;'],
      'allowedOriginRules': <List<String>>[
        <String>['https://example.com/*'],
      ],
      'mainFrameOnly': <bool>[true],
    });
  });

  test('serializes snapshot crop and returns PNG bytes', () async {
    late MethodCall recordedCall;
    final png = Uint8List.fromList(<int>[137, 80, 78, 71]);
    messenger.setMockMethodCallHandler(OhosWebViewExtensions.channel, (
      MethodCall call,
    ) async {
      recordedCall = call;
      return png;
    });

    final Uint8List? result = await OhosWebViewExtensions.takeSnapshot(
      instanceId: 23,
      config: const OhosWebViewSnapshotConfig(
        rect: Rect.fromLTWH(1, 2, 30, 40),
        targetWidth: 120,
      ),
    );

    expect(recordedCall.method, 'takeSnapshot');
    expect(recordedCall.arguments, <String, Object?>{
      'instanceId': 23,
      'rectX': 1.0,
      'rectY': 2.0,
      'rectWidth': 30.0,
      'rectHeight': 40.0,
      'targetWidth': 120,
    });
    expect(result, png);
  });

  test('new-window navigate maps to true for the native channel', () async {
    OhosCreateWindowRequest? receivedRequest;
    OhosWebViewExtensions.setOnCreateWindow(
      instanceId: 31,
      callback: (OhosCreateWindowRequest request) {
        receivedRequest = request;
        return NavigationDecision.navigate;
      },
    );

    final Object? result = await sendNativeMethodCall(
      messenger,
      const MethodCall('onCreateWindow', <String, Object>{
        'instanceId': 31,
        'url': 'https://example.com/popup',
        'isUserGesture': true,
        'isDialog': false,
      }),
    );

    expect(result, true);
    expect(receivedRequest?.url, 'https://example.com/popup');
    expect(receivedRequest?.isUserGesture, true);
    expect(receivedRequest?.isDialog, false);
  });

  test('new-window prevent maps to false for the native channel', () async {
    OhosWebViewExtensions.setOnCreateWindow(
      instanceId: 37,
      callback: (_) async => NavigationDecision.prevent,
    );

    final Object? result = await sendNativeMethodCall(
      messenger,
      const MethodCall('onCreateWindow', <String, Object>{
        'instanceId': 37,
        'url': '',
        'isUserGesture': false,
        'isDialog': true,
      }),
    );

    expect(result, false);
  });
}

Future<Object?> sendNativeMethodCall(
  TestDefaultBinaryMessenger messenger,
  MethodCall call,
) async {
  final reply = Completer<ByteData?>();
  await messenger.handlePlatformMessage(
    OhosWebViewExtensions.channelName,
    const StandardMethodCodec().encodeMethodCall(call),
    reply.complete,
  );
  return const StandardMethodCodec().decodeEnvelope((await reply.future)!);
}
