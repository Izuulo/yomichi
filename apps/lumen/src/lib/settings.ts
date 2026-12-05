import { invoke } from '@tauri-apps/api/core';

export type ProviderId = 'exa' | 'gemini' | 'perplexity';
export type KeySource = 'keyring' | 'env' | 'not_set' | 'unavailable';

export interface Settings {
  search_provider: 'exa' | 'perplexity';
  answer_provider: 'gemini' | 'perplexity';
  gemini_model: string;
  perplexity_model: string;
  results: number;
  depth: 'fast' | 'deep';
}

export interface ModelInfo {
  id: string;
  input: number | null;
  output: number | null;
  cache_read: number | null;
}

export const keyStatus = () => invoke<Record<ProviderId, KeySource>>('key_status');
export const setKey = (providerId: ProviderId, key: string) => invoke<void>('set_key', { providerId, key });
export const clearKey = (providerId: ProviderId) => invoke<void>('clear_key', { providerId });
export const getSettings = () => invoke<Settings>('get_settings');
export const saveSettings = (s: Settings) => invoke<Settings>('set_settings', { new: s });
export const listModels = () => invoke<ModelInfo[]>('list_models');

export function sourceLabel(source: KeySource | undefined, envVar: string): string {
  switch (source) {
    case 'keyring': return 'Saved in keyring';
    case 'env': return `From ${envVar}`;
    case 'unavailable': return 'Keyring unavailable';
    default: return 'Not set';
  }
}

export function price(m: ModelInfo): string {
  if (m.input == null || m.output == null) return '';
  return `$${m.input} in · $${m.output} out per 1M`;
}
