// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import { BinaryMessenger } from '@ohos/flutter_ohos/src/main/ets/plugin/common/BinaryMessenger';
import Any from '@ohos/flutter_ohos/src/main/ets/plugin/common/Any';
import MethodCall from '@ohos/flutter_ohos/src/main/ets/plugin/common/MethodCall';
import MethodChannel, {
  MethodCallHandler,
  MethodResult
} from '@ohos/flutter_ohos/src/main/ets/plugin/common/MethodChannel';
import Log from '@ohos/flutter_ohos/src/main/ets/util/Log';
import { InstanceManager } from './InstanceManager';

const TAG: string = 'OhosWebViewExtensions';
const CHANNEL_NAME: string = 'plugins.flutter.io/webview_ohos/extensions';

/** Native WebView operations exposed through the extension channel. */
export interface OhosWebViewExtensionsTarget {
  setDocumentStartJavaScripts(
    sources: Array<string>,
    allowedOriginRules: Array<Array<string>>,
    mainFrameOnly: Array<boolean>
  ): void;

  takeSnapshot(
    rectX: number | null,
    rectY: number | null,
    rectWidth: number | null,
    rectHeight: number | null,
    targetWidth: number | null
  ): Promise<Uint8Array>;
}

/**
 * Isolated channel for OHOS-only APIs that are not part of the upstream
 * webview_flutter platform interface.
 *
 * The CPF source tag contains generated Pigeon bindings but not their OHOS
 * Pigeon input. Keeping these additions on a separate channel avoids editing
 * generated files that cannot be reproduced from this repository.
 */
export class OhosWebViewExtensionsChannel implements MethodCallHandler {
  private channel: MethodChannel;
  private instanceManager: InstanceManager;

  constructor(binaryMessenger: BinaryMessenger, instanceManager: InstanceManager) {
    this.instanceManager = instanceManager;
    this.channel = new MethodChannel(binaryMessenger, CHANNEL_NAME);
    this.channel.setMethodCallHandler(this);
  }

  dispose(): void {
    this.channel.setMethodCallHandler(null);
  }

  onMethodCall(call: MethodCall, result: MethodResult): void {
    switch (call.method) {
      case 'setDocumentStartJavaScripts':
        this.setDocumentStartJavaScripts(call, result);
        return;
      case 'takeSnapshot':
        this.takeSnapshot(call, result);
        return;
      default:
        result.notImplemented();
    }
  }

  private getWebView(call: MethodCall): OhosWebViewExtensionsTarget {
    const instanceId: number = call.argument('instanceId') as number;
    return this.instanceManager.getInstance(instanceId) as OhosWebViewExtensionsTarget;
  }

  private setDocumentStartJavaScripts(call: MethodCall, result: MethodResult): void {
    try {
      const sources: Array<string> = call.argument('sources') as Array<string>;
      const allowedOriginRules: Array<Array<string>> =
        call.argument('allowedOriginRules') as Array<Array<string>>;
      const mainFrameOnly: Array<boolean> =
        call.argument('mainFrameOnly') as Array<boolean>;
      this.getWebView(call).setDocumentStartJavaScripts(
        sources,
        allowedOriginRules,
        mainFrameOnly
      );
      result.success(null);
    } catch (error) {
      this.reportError('document-start-script-error', error, result);
    }
  }

  private takeSnapshot(call: MethodCall, result: MethodResult): void {
    const rectX: number | null = call.argument('rectX') as number | null;
    const rectY: number | null = call.argument('rectY') as number | null;
    const rectWidth: number | null = call.argument('rectWidth') as number | null;
    const rectHeight: number | null = call.argument('rectHeight') as number | null;
    const targetWidth: number | null = call.argument('targetWidth') as number | null;
    this.getWebView(call).takeSnapshot(
      rectX,
      rectY,
      rectWidth,
      rectHeight,
      targetWidth
    ).then((bytes: Uint8Array) => {
      result.success(bytes);
    }).catch((error: Error) => {
      this.reportError('snapshot-error', error, result);
    });
  }

  /** Sends a popup request to Dart. A failed or missing handler prevents it. */
  onCreateWindow(
    instanceId: number,
    url: string,
    isUserGesture: boolean,
    isDialog: boolean,
    callback: (navigate: boolean) => void
  ): void {
    this.channel.invokeMethod(
      'onCreateWindow',
      {
        'instanceId': instanceId,
        'url': url,
        'isUserGesture': isUserGesture,
        'isDialog': isDialog
      },
      {
        success: (value: Any) => callback(value === true),
        error: (code: string, message: string, details: Any) => {
          Log.e(TAG, `Dart onCreateWindow failed: ${code} ${message}`);
          callback(false);
        },
        notImplemented: () => callback(false)
      }
    );
  }

  private reportError(code: string, error: Error, result: MethodResult): void {
    const message: string = error instanceof Error ? error.message : String(error);
    Log.e(TAG, `${code}: ${message}`);
    result.error(code, message, null);
  }
}
