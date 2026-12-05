<script lang="ts">
  import Composer from './lib/Composer.svelte';

  function ask(question: string) {
    console.info('ask', question); // replaced by the ask command in the pipeline plan
  }
</script>

<div class="window">
  <header class="topbar" data-tauri-drag-region>
    <button class="icon" aria-label="Settings">
      <svg aria-hidden="true" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"><path d="M12.22 2h-.44a2 2 0 0 0-2 2v.18a2 2 0 0 1-1 1.73l-.43.25a2 2 0 0 1-2 0l-.15-.08a2 2 0 0 0-2.73.73l-.22.38a2 2 0 0 0 .73 2.73l.15.1a2 2 0 0 1 1 1.72v.51a2 2 0 0 1-1 1.74l-.15.09a2 2 0 0 0-.73 2.73l.22.38a2 2 0 0 0 2.73.73l.15-.08a2 2 0 0 1 2 0l.43.25a2 2 0 0 1 1 1.73V20a2 2 0 0 0 2 2h.44a2 2 0 0 0 2-2v-.18a2 2 0 0 1 1-1.73l.43-.25a2 2 0 0 1 2 0l.15.08a2 2 0 0 0 2.73-.73l.22-.39a2 2 0 0 0-.73-2.73l-.15-.08a2 2 0 0 1-1-1.74v-.5a2 2 0 0 1 1-1.74l.15-.09a2 2 0 0 0 .73-2.73l-.22-.38a2 2 0 0 0-2.73-.73l-.15.08a2 2 0 0 1-2 0l-.43-.25a2 2 0 0 1-1-1.73V4a2 2 0 0 0-2-2z"/><circle cx="12" cy="12" r="3"/></svg>
    </button>
  </header>
  <main class="chat">
    <p class="hint">Ctrl+K history · Ctrl+N new · Ctrl+, settings</p>
  </main>
  <footer class="composer-row">
    <Composer onsend={ask} />
  </footer>
</div>

<style>
  .topbar { display: flex; justify-content: flex-end; padding: 6px 8px 0 0; }
  .icon {
    width: 40px; height: 40px; padding: 0; border: 0; border-radius: 999px;
    display: flex; align-items: center; justify-content: center;
    background: transparent; color: var(--muted); cursor: pointer;
  }
  .icon:hover { background: var(--hover); color: var(--fg); }
  .chat { flex-grow: 1; display: flex; flex-direction: column; align-items: center; justify-content: flex-end; }
  .hint { margin: 0 0 6px; font-size: 13px; color: var(--muted); }
  .composer-row { display: flex; justify-content: center; padding: 18px 0 26px; }
</style>
