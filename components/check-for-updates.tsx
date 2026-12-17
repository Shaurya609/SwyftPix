import React, { useRef, useState } from 'react';
import { Alert, Pressable } from 'react-native';
import { requireOptionalNativeModule } from 'expo-modules-core';
import { ThemedText } from './themed-text';

type Updates = {
  check(): Promise<{ available: boolean; version: string }>;
  install(version: string): Promise<'permission' | 'installer'>;
};

export function CheckForUpdates() {
  const updates = requireOptionalNativeModule<Updates>('SwyftPixUpdate');
  const [busy, setBusy] = useState(false);
  const pending = useRef(false);
  if (!updates) return null;

  async function run(action: 'check' | 'install', version?: string) {
    if (!updates || pending.current) return;
    pending.current = true;
    setBusy(true);
    try {
      if (action === 'install') {
        const status = await updates.install(version ?? '');
        if (status === 'permission') Alert.alert('Allow updates', 'If you choose to allow installs from SwyftPix in Android Settings, return here and check for updates again.');
        return;
      }
      const offer = await updates.check();
      if (!offer.available) Alert.alert('SwyftPix is up to date');
      else Alert.alert('SwyftPix ' + offer.version, 'Download the verified update? Android will ask before installing it.', [
        { text: 'Later', style: 'cancel' },
        { text: 'Download', onPress: () => { void run('install', offer.version); } },
      ]);
    } catch (error) {
      Alert.alert('Could not update SwyftPix', error instanceof Error ? error.message : 'Please try again.');
    } finally {
      pending.current = false;
      setBusy(false);
    }
  }
  return <Pressable accessibilityRole="button" disabled={busy} onPress={() => { void run('check'); }} style={{ padding: 12 }}>
    <ThemedText>{busy ? 'Working…' : 'Check for app updates'}</ThemedText>
  </Pressable>;
}
