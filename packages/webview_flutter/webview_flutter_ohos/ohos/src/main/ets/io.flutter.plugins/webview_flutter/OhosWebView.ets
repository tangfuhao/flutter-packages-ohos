// Copyright (c) 2023 Hunan OpenValley Digital Industry Development Co., Ltd.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE_ODID file.

import web_webview from '@ohos.web.webview'
import PlatformView from '@ohos/flutter_ohos/src/main/ets/plugin/platform/PlatformView';
import { WebViewPlatformView } from './WebViewHostApiImpl';
import { commonEventManager } from '@kit.BasicServicesKit';
@Observed
export declare class Params {
  direction: Direction
  platformView: PlatformView
}

@Component
export struct OhosWebView {
  @ObjectLink params: Params;
  webView: WebViewPlatformView = this.params.platformView as WebViewPlatformView;
  controller: web_webview.WebviewController = this.webView.getController();
  lastExecTime = 0;

  @State textZoomRatio: number = this.webView.getWebSettings().getTextZoom();
  @State disposed: boolean = false;
  private subscriber: commonEventManager.CommonEventSubscriber | null = null;

  aboutToAppear() {
    this.webView.getWebSettings().onTextZoomChanged((ratio: number) => {
      this.textZoomRatio = ratio;
    });
    this.webView.setOnDisposeCallback(() => {
      this.disposed = true;
    });

    commonEventManager.createSubscriber(
      { events: ["usual.event.CLICK_STATUSBAR"] }, (err, subscriber) => {
      this.subscriber = subscriber
      if(subscriber !== null) {
        commonEventManager.subscribe(subscriber, (err, data) => {
          this.throttle(() => {
            this.webView.waitControllerAttached().then(() => {
              this.controller?.scrollTo(0, 0, 1000);
            });
          }, 1000)
        })
      }
    });
  }

  throttle(func: Function, delay: number) {
    const currentTime = Date.now();
    if (currentTime - this.lastExecTime >= delay) {
      func();
      this.lastExecTime = currentTime;
    }
  }

  aboutToDisappear() {
    commonEventManager.unsubscribe(this.subscriber);
  }

  getMixedModeValue(): MixedMode {
    const mode: number = this.webView.getWebSettings().getMixedMode();
    switch (mode) {
      case 0:
        return MixedMode.All;
      case 1:
        return MixedMode.Compatible;
      case 2:
        return MixedMode.None;
      default:
        return MixedMode.None;
    }
  }

  getOverScrollModeValue(): OverScrollMode {
    const mode: number = this.webView.getWebSettings().getOverScrollMode();
    switch (mode) {
      case 0:
        return OverScrollMode.NEVER;
      case 1:
        return OverScrollMode.ALWAYS;
      default:
        return OverScrollMode.NEVER;
    }
  }

  build() {
    Column() {
      if (!this.disposed) {
        Web(
          {
            src: this.webView.getUrl(),
            controller: this.controller
          })
          .keyboardAvoidMode(WebKeyboardAvoidMode.RESIZE_VISUAL)
          .javaScriptOnDocumentStart(this.webView.getDocumentStartJavaScripts())
          .backgroundColor(this.webView.getWebSettings().getBackgroundColor())
          .onDownloadStart(this.webView.onDownloadStart)
          .onPageBegin(this.webView.onPageBegin)
          .onPageEnd(this.webView.onPageEnd)
          .onErrorReceive(this.webView.onErrorReceive)
          .onHttpErrorReceive(this.webView.onHttpErrorReceive)
          .onRefreshAccessedHistory(this.webView.onRefreshAccessedHistory)
          .onProgressChange(this.webView.onProgressChange)
          .onGeolocationShow(this.webView.onGeolocationShow)
          .onGeolocationHide(this.webView.onGeolocationHide)
          .onShowFileSelector(this.webView.onShowFileSelector)
          .onPermissionRequest(this.webView.onPermissionRequest)
          .onConsole(this.webView.onConsoleMessage)
          .onWindowExit(this.webView.onWindowExit)
          .domStorageAccess(this.webView.getWebSettings().getDomStorageEnabled())
          .allowWindowOpenMethod(this.webView.getWebSettings().getJavaScriptCanOpenWindowsAutomatically())
          .multiWindowAccess(this.webView.getWebSettings().getSupportMultipleWindows())
          .javaScriptAccess(this.webView.getWebSettings().getJavaScriptEnabled())
          .mediaPlayGestureAccess(this.webView.getWebSettings().getMediaPlaybackRequiresUserGesture())
          .zoomAccess(this.webView.getWebSettings().getSupportZoom())
          .overviewModeAccess(this.webView.getWebSettings().getLoadWithOverviewMode())
          .wideViewModeAccess(this.webView.getWebSettings().getUseWideViewPort())
          .fileAccess(this.webView.getWebSettings().getAllowFileAccess())
          .textZoomRatio(this.textZoomRatio)
          .onScroll(this.webView.onScroll)
          .onControllerAttached(this.webView.onControllerAttached)
          .onAreaChange((oldValue: Area, newValue: Area) => {
            const widthVp: number = Number.parseFloat(String(newValue.width));
            const heightVp: number = Number.parseFloat(String(newValue.height));
            this.webView.setViewportSize(vp2px(widthVp), vp2px(heightVp));
          })
          .onWindowNew(this.webView.onWindowNew)
          .onSslErrorEventReceive((event) => {
            // Never continue through an invalid certificate. Applications can
            // render their own error UI from the navigation error callbacks.
            event.handler.handleCancel();
          })
          .onHttpAuthRequest(this.webView.onHttpAuthRequest)
          .onAlert(this.webView.onJsAlert)
          .onConfirm(this.webView.onJsConfirm)
          .onPrompt(this.webView.onJsPrompt)
          .mixedMode(this.getMixedModeValue())
          .overScrollMode(this.getOverScrollModeValue())
          .onOverrideUrlLoading(this.webView.onOverrideUrlLoading)
          .onFullScreenEnter(this.webView.onFullScreenEnter)
          .onFullScreenExit(this.webView.onFullScreenExit)
      }
    }
  }
}

@Builder
export function WebBuilder(params: Params) {
  OhosWebView({
    params: params,
    webView: params.platformView as WebViewPlatformView,
    controller: (params.platformView as WebViewPlatformView).getController()
  }).backgroundColor(Color.Transparent)
}
