<script lang="ts">
  import Composer from './lib/Composer.svelte';
  import Settings from './lib/Settings.svelte';

  let settingsOpen = $state(false);

  function onkeydown(event: KeyboardEvent) {
    if (event.ctrlKey && event.key === ',') {
      event.preventDefault();
      settingsOpen = !settingsOpen;
    }
  }

  function ask(question: string) {
    console.info('ask', question); // replaced by the ask command in the pipeline plan
  }
</script>

<svelte:window {onkeydown} />

<div class="window">
  <header class="topbar" data-tauri-drag-region>
    <button class="icon" class:open={settingsOpen} aria-label={settingsOpen ? 'Close settings' : 'Settings'}
      aria-expanded={settingsOpen} onclick={() => (settingsOpen = !settingsOpen)}>
      <svg aria-hidden="true" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"><path d="M12.22 2h-.44a2 2 0 0 0-2 2v.18a2 2 0 0 1-1 1.73l-.43.25a2 2 0 0 1-2 0l-.15-.08a2 2 0 0 0-2.73.73l-.22.38a2 2 0 0 0 .73 2.73l.15.1a2 2 0 0 1 1 1.72v.51a2 2 0 0 1-1 1.74l-.15.09a2 2 0 0 0-.73 2.73l.22.38a2 2 0 0 0 2.73.73l.15-.08a2 2 0 0 1 2 0l.43.25a2 2 0 0 1 1 1.73V20a2 2 0 0 0 2 2h.44a2 2 0 0 0 2-2v-.18a2 2 0 0 1 1-1.73l.43-.25a2 2 0 0 1 2 0l.15.08a2 2 0 0 0 2.73-.73l.22-.39a2 2 0 0 0-.73-2.73l-.15-.08a2 2 0 0 1-1-1.74v-.5a2 2 0 0 1 1-1.74l.15-.09a2 2 0 0 0 .73-2.73l-.22-.38a2 2 0 0 0-2.73-.73l-.15.08a2 2 0 0 1-2 0l-.43-.25a2 2 0 0 1-1-1.73V4a2 2 0 0 0-2-2z"/><circle cx="12" cy="12" r="3"/></svg>
    </button>
  </header>
  <main class="chat"></main>
  <footer class="composer-row">
    <Composer onsend={ask} />
    <p class="hint">
      <span>Ctrl+K history · Ctrl+N new · Ctrl+, settings</span>
      <span class="bar" aria-hidden="true"></span>
      <span class="disclaimer">Lumen can make mistakes. Check the sources.</span>
    </p>
  </footer>
  {#if settingsOpen}
    <Settings onclose={() => (settingsOpen = false)} />
  {/if}
</div>

<style>
  .topbar { display: flex; justify-content: flex-end; padding: 6px 8px 0 0; }
  .icon {
    width: 40px; height: 40px; padding: 0; border: 0; border-radius: 999px;
    display: flex; align-items: center; justify-content: center;
    background: transparent; color: var(--muted); cursor: pointer;
  }
  .icon:hover { background: var(--hover); color: var(--fg); }
  .icon.open { background: var(--pill); color: var(--fg); }
  .chat { flex-grow: 1; }
  .composer-row { display: flex; flex-direction: column; align-items: center; padding: 18px 0 14px; }
  .hint { display: flex; align-items: center; gap: 12px; margin: 12px 0 0; font-size: 12.5px; color: var(--muted); }
  .bar { width: 1px; height: 12px; background: var(--muted); opacity: 0.4; }
  .disclaimer { opacity: 0.7; }
</style>
