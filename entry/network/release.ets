import { preferences } from '@kit.ArkData';

// Release always uses the system network, regardless of settings from older builds.
export function restoreNetwork(_store?: preferences.Preferences): boolean { return false; }
export function networkLabel(_enabled: boolean): string { return ''; }
export function changeNetwork(_enabled: boolean, _store: preferences.Preferences | undefined, _done: () => void): void {}
export function imageNetwork(_enabled: boolean): boolean { return true; }
