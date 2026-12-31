import { webview } from '@kit.ArkWeb';
import { preferences } from '@kit.ArkData';
import { connection } from '@kit.NetworkKit';

export function restoreNetwork(store?: preferences.Preferences): boolean {
  try { return store?.getSync('debugProxy', false) === true; } catch (_) { return false; }
}

export function networkLabel(enabled: boolean): string {
  return enabled ? '关闭调试代理 · 7890' : '开启调试代理 · 7890';
}

export function changeNetwork(enabled: boolean, store: preferences.Preferences | undefined, done: () => void): void {
  const applied = (): void => {
    try { store?.putSync('debugProxy', enabled); store?.flush().catch(() => {}); } catch (_) {}
    done();
  };
  if (enabled) {
    const config = new webview.ProxyConfig();
    config.insertProxyRule('http://127.0.0.1:7890');
    webview.ProxyController.applyProxyOverride(config, applied);
  } else {
    webview.ProxyController.removeProxyOverride(applied);
  }
}

export function imageNetwork(enabled: boolean): boolean | connection.HttpProxy {
  return enabled ? { host: '127.0.0.1', port: 7890, exclusionList: [] } : true;
}
