<script lang="ts">
  import { onMount } from 'svelte';
  import { cubicOut } from 'svelte/easing';
  import { fade } from 'svelte/transition';
  import ModelPicker from './ModelPicker.svelte';
  import StatsView from './StatsView.svelte';
  import {
    clearKey, getSettings, keyStatus, listModels, saveSettings, setKey, sourceLabel,
    type KeySource, type ModelInfo, type ProviderId, type Settings,
  } from './settings';

  let { onclose }: { onclose: () => void } = $props();

  const KEYS: { id: ProviderId; label: string; env: string; placeholder: string }[] = [
    { id: 'perplexity', label: 'Perplexity API key', env: 'PERPLEXITY_API_KEY', placeholder: 'pplx-…' },
    { id: 'exa', label: 'Exa API key', env: 'EXA_API_KEY', placeholder: 'Paste key' },
    { id: 'gemini', label: 'Gemini API key', env: 'GEMINI_API_KEY', placeholder: 'Paste key' },
  ];

  let settings = $state<Settings | null>(null);
  let status = $state<Partial<Record<ProviderId, KeySource>>>({});
  let drafts = $state<Record<ProviderId, string>>({ exa: '', gemini: '', perplexity: '' });
  let models = $state<ModelInfo[]>([]);
  let modelsNote = $state('');
  let error = $state('');
  let tab = $state<'keys' | 'stats'>('keys');

  const usesPerplexity = $derived(
    settings?.search_provider === 'perplexity' || settings?.answer_provider === 'perplexity',
  );
  const visibleKeys = $derived(
    KEYS.filter((k) =>
      k.id === 'perplexity' ? usesPerplexity
      : k.id === 'exa' ? settings?.search_provider === 'exa'
      : settings?.answer_provider === 'gemini',
    ),
  );
  const perplexityReady = $derived(status.perplexity === 'keyring' || status.perplexity === 'env');

  async function refreshStatus() {
    status = await keyStatus();
  }

  async function loadModels() {
    if (settings?.answer_provider !== 'perplexity' || !perplexityReady) {
      models = [];
      modelsNote = '';
      return;
    }
    modelsNote = 'Loading models…';
    try {
      models = await listModels();
      modelsNote = '';
    } catch (e) {
      models = [];
      modelsNote = String(e);
    }
  }

  onMount(async () => {
    try {
      settings = await getSettings();
      await refreshStatus();
      await loadModels();
    } catch (e) {
      error = String(e);
    }
  });

  async function update(patch: Partial<Settings>) {
    if (!settings) return;
    const answerChanged = patch.answer_provider && patch.answer_provider !== settings.answer_provider;
    try {
      settings = await saveSettings({ ...settings, ...patch });
      error = '';
      if (answerChanged) await loadModels();
    } catch (e) {
      error = String(e);
    }
  }

  async function saveKey(id: ProviderId) {
    const key = drafts[id].trim();
    if (!key) return;
    try {
      await setKey(id, key);
      drafts[id] = '';
      error = '';
      await refreshStatus();
      if (id === 'perplexity') await loadModels();
    } catch (e) {
      error = String(e);
    }
  }

  async function removeKey(id: ProviderId) {
    try {
      await clearKey(id);
      await refreshStatus();
      if (id === 'perplexity') await loadModels();
    } catch (e) {
      error = String(e);
    }
  }

  const still = typeof matchMedia === 'function' && matchMedia('(prefers-reduced-motion: reduce)').matches;

  /** Rises from the sidebar's Settings button: a little scale and lift, plus fade and un-blur. */
  function appear(_node: Element, { out = false } = {}) {
    return {
      duration: still ? 0 : out ? 140 : 220,
      easing: cubicOut,
      css: (t: number) => `
        opacity: ${t};
        transform: translateY(${(1 - t) * 8}px) scale(${0.96 + t * 0.04});
        filter: blur(${(1 - t) * 6}px);`,
    };
  }

  function onkeydown(event: KeyboardEvent) {
    if (event.key === 'Escape') onclose();
  }
</script>

<svelte:window {onkeydown} />

<div class="scrim" aria-hidden="true" onclick={onclose} transition:fade={{ duration: still ? 0 : 200 }}></div>

<section class="sheet" aria-label="Settings" in:appear out:appear={{ out: true }}>
  <nav aria-label="Settings sections">
    <button class="tab" aria-current={tab === 'keys' ? 'page' : undefined} onclick={() => (tab = 'keys')}>Keys</button>
    <button class="tab" aria-current={tab === 'stats' ? 'page' : undefined} onclick={() => (tab = 'stats')}>Stats</button>
  </nav>

  {#if tab === 'stats'}
    <StatsView />
  {:else if settings}
    <div class="choices">
      <div role="radiogroup" aria-label="Search with" class="choice">
        <span class="name">Search with</span>
        {#each [['exa', 'Exa'], ['perplexity', 'Perplexity']] as [id, label] (id)}
          <button role="radio" class="word" aria-checked={settings.search_provider === id}
            onclick={() => update({ search_provider: id as Settings['search_provider'] })}>{label}</button>
        {/each}
      </div>
      <div role="radiogroup" aria-label="Answer with" class="choice">
        <span class="name">Answer with</span>
        {#each [['gemini', 'Gemini'], ['perplexity', 'Perplexity']] as [id, label] (id)}
          <button role="radio" class="word" aria-checked={settings.answer_provider === id}
            onclick={() => update({ answer_provider: id as Settings['answer_provider'] })}>{label}</button>
        {/each}
      </div>
    </div>

    {#each visibleKeys as k (k.id)}
      <div class="field">
        <label for={`key-${k.id}`}>
          {k.label}
          <span class:unset={status[k.id] === 'not_set'} class:bad={status[k.id] === 'unavailable'}>
            {sourceLabel(status[k.id], k.env)}
          </span>
        </label>
        <div class="row">
          <input id={`key-${k.id}`} type="password" autocomplete="off" spellcheck="false"
            placeholder={status[k.id] === 'keyring' ? 'Paste a new key to replace it' : k.placeholder}
            bind:value={drafts[k.id]}
            onkeydown={(e) => e.key === 'Enter' && saveKey(k.id)} />
          {#if drafts[k.id].trim()}
            <button class="pill" onclick={() => saveKey(k.id)}>Save</button>
          {:else if status[k.id] === 'keyring'}
            <button class="pill quiet" onclick={() => removeKey(k.id)}>Remove</button>
          {/if}
        </div>
      </div>
    {/each}

    <div class="field">
      {#if settings.answer_provider === 'perplexity'}
        <label for="model">Model {#if modelsNote === 'Loading models…'}<span>{modelsNote}</span>{/if}</label>
        {#if models.length}
          <ModelPicker {models} value={settings.perplexity_model}
            onpick={(id) => update({ perplexity_model: id })} />
        {:else}
          <input id="model" value={settings.perplexity_model} disabled
            title={perplexityReady ? '' : 'Add a Perplexity key to pick a model'} />
        {/if}
        {#if modelsNote && modelsNote !== 'Loading models…'}<p class="note" role="status">{modelsNote}</p>{/if}
      {:else}
        <label for="model">Model</label>
        <input id="model" value={settings.gemini_model} spellcheck="false"
          onchange={(e) => update({ gemini_model: e.currentTarget.value })} />
      {/if}
    </div>

    <div class="choices rule">
      <div role="radiogroup" aria-label="Results" class="choice">
        <span class="name">Results</span>
        {#each [3, 4, 5] as n (n)}
          <button role="radio" class="word" aria-checked={settings.results === n}
            onclick={() => update({ results: n })}>{n}</button>
        {/each}
      </div>
      <div role="radiogroup" aria-label="Search depth" class="choice">
        <span class="name">Search depth</span>
        {#each [['fast', 'Fast'], ['deep', 'Deep']] as [id, label] (id)}
          <button role="radio" class="word" aria-checked={settings.depth === id}
            onclick={() => update({ depth: id as Settings['depth'] })}>{label}</button>
        {/each}
      </div>
    </div>
  {/if}

  {#if tab === 'keys'}
    {#if error}<p class="error" role="alert">{error}</p>{/if}
    <span class="foot">Keys are stored in your system keyring, never on disk.</span>
  {/if}
</section>

<style>
  .scrim {
    position: absolute; inset: 0; z-index: 9; border-radius: inherit;
    background: rgb(0 0 0 / 0.18);
    -webkit-backdrop-filter: blur(6px); backdrop-filter: blur(6px);
  }
  .sheet {
    /* Just above the Settings button at the foot of the sidebar. */
    transform-origin: bottom left;
    position: absolute; bottom: 62px; left: 16px; width: 440px; box-sizing: border-box;
    max-width: calc(100% - 32px); max-height: calc(100% - 80px); overflow-y: auto;
    background: var(--surface);
    -webkit-backdrop-filter: blur(28px) saturate(1.4); backdrop-filter: blur(28px) saturate(1.4);
    border-radius: 14px; padding: 20px 22px 22px;
    display: flex; flex-direction: column; gap: 18px;
    box-shadow: 0 12px 32px rgb(0 0 0 / 0.45), 0 0 0 1px rgb(255 255 255 / 0.06);
    z-index: 10;
  }
  nav { display: flex; gap: 20px; }
  .tab { background: none; border: 0; padding: 0; color: var(--muted); cursor: pointer; }
  .tab[aria-current='page'] { color: var(--fg); font-weight: 700; }
  .tab:hover { color: var(--fg); }
  .choices { display: flex; flex-direction: column; gap: 10px; }
  .rule { border-top: 1px solid var(--rule); padding-top: 16px; }
  .choice { display: flex; align-items: baseline; gap: 18px; font-size: 14px; }
  .name { width: 110px; font-size: 13px; color: var(--muted); }
  .word { background: none; border: 0; padding: 0; color: var(--muted); cursor: pointer; }
  .word:hover { color: var(--fg); }
  .word[aria-checked='true'] { color: var(--fg); font-weight: 700; }
  .field { display: flex; flex-direction: column; gap: 6px; }
  label { font-size: 13px; color: var(--muted); display: flex; justify-content: space-between; gap: 12px; }
  label .unset { color: var(--fg); }
  label .bad { color: var(--danger); }
  .row { display: flex; gap: 8px; }
  input {
    flex-grow: 1; min-width: 0; background: var(--field); border: 0; border-radius: 6px;
    padding: 9px 12px; color: var(--fg); font: inherit; font-size: 14px; outline: none;
  }
  input:focus-visible { box-shadow: 0 0 0 1px var(--link); }
  input:disabled { opacity: 0.6; }
  input::placeholder { color: var(--muted); }
  .pill {
    border: 0; border-radius: 999px; padding: 0 16px; cursor: pointer;
    background: var(--primary); color: var(--ink); font-size: 13.5px;
  }
  .pill.quiet { background: var(--pill); color: var(--muted); }
  .pill.quiet:hover { color: var(--danger); }
  .note { margin: 0; font-size: 12.5px; line-height: 1.45; color: var(--danger); }
  .error { margin: 0; font-size: 13px; color: var(--danger); }
  .foot { font-size: 12.5px; color: var(--muted); }
</style>
