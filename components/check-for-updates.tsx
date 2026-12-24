import React, { useEffect, useRef, useState } from 'react';
import { Alert, AppState, Pressable } from 'react-native';
import { requireOptionalNativeModule } from 'expo-modules-core';
import { ThemedText } from './themed-text';

type Updates = {
  check(): Promise<{ available: boolean; version: string }>;
  canInstall(): boolean;
  openInstallSettings(): void;
  install(version: string): Promise<void>;
};

const updates = requireOptionalNativeModule<Updates>('SwyftPixUpdate');
let checkedOnLaunch = false;

export function CheckForUpdates() {
  const [busy, setBusy] = useState(false);
  const pending = useRef(false);
  const waitingForPermission = useRef<string | null>(null);

  async function run(action: 'check' | 'install', version = '', automatic = false) {
    if (!updates || pending.current) return;
    pending.current = true;
    if (!automatic) setBusy(true);
    try {
      if (action === 'install') {
        if (!updates.canInstall()) {
          Alert.alert('Allow app updates', 'Allow installs from SwyftPix in Android Settings. The download will continue when you return.', [
            { text: 'Cancel', style: 'cancel' },
            { text: 'Open Settings', onPress: () => {
              try {
                waitingForPermission.current = version;
                updates.openInstallSettings();
              } catch {
                waitingForPermission.current = null;
                Alert.alert('Could not open Android Settings');
              }
            } },
          ]);
          return;
        }
        await updates.install(version);
        return;
      }
      const offer = await updates.check();
      if (AppState.currentState !== 'active') return;
      if (!offer.available) {
        if (!automatic) Alert.alert('SwyftPix is up to date');
      } else Alert.alert('SwyftPix ' + offer.version, 'Download this update? Android will ask before installing it.', [
        { text: 'Later', style: 'cancel' },
        { text: 'Download', onPress: () => { void run('install', offer.version); } },
      ]);
    } catch (error) {
      if (!automatic) Alert.alert('Could not update SwyftPix', error instanceof Error ? error.message : 'Please try again.');
    } finally {
      pending.current = false;
      setBusy(false);
    }
  }

  useEffect(() => {
    const timer = setTimeout(() => {
      if (checkedOnLaunch || AppState.currentState !== 'active' || pending.current) return;
      checkedOnLaunch = true;
      void run('check', '', true);
    }, 4000);
    const subscription = AppState.addEventListener('change', state => {
      const version = waitingForPermission.current;
      if (state !== 'active' || !version) return;
      waitingForPermission.current = null;
      if (updates?.canInstall()) void run('install', version);
    });
    return () => {
      clearTimeout(timer);
      subscription.remove();
    };
  }, []);

  if (!updates) return null;
  return <Pressable accessibilityRole="button" disabled={busy} onPress={() => { void run('check'); }} style={{ padding: 12 }}>
    <ThemedText>{busy ? 'Working…' : 'Check for app updates'}</ThemedText>
  </Pressable>;
}
