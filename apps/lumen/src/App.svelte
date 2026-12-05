<script lang="ts">
  import { onMount, tick } from 'svelte';
  import Answer from './lib/Answer.svelte';
  import Composer from './lib/Composer.svelte';
  import Settings from './lib/Settings.svelte';
  import Sidebar from './lib/Sidebar.svelte';
  import { conversations } from './lib/conversations.svelte';
  import { loadConversation, newConversationId, toTurns } from './lib/history';
  import { apply, ask as startTurn, cancel, onTurn, type Turn } from './lib/turns';

  const SIDEBAR_KEY = 'lumen.sidebar';

  let settingsOpen = $state(false);
  let sidebarOpen = $state(localStorage.getItem(SIDEBAR_KEY) !== 'collapsed');
  let turns = $state<Turn[]>([]);
  /** The chat on screen; it's saved under this id from its first question. */
  let conversationId = $state(newConversationId());
  let chat = $state<HTMLElement>();
  let composer = $state<ReturnType<typeof Composer>>();
  let stick = true;
  let nextId = Date.now();

  const current = $derived(turns.at(-1));
  const busy = $derived(current?.phase === 'searching' || current?.phase === 'writing');

  onMount(() => {
    conversations.refresh();
    const unlisten = onTurn((id, event) => {
      const turn = turns.find((t) => t.id === id);
      if (turn) apply(turn, event);
      // Saved by now: a new chat shows up when it starts, and the list re-sorts.
      if (event.type !== 'chunk' && event.type !== 'sources') conversations.refresh();
      follow();
    });
    return () => { unlisten.then((off) => off()); };
  });

  async function follow() {
    if (!stick || !chat) return;
    await tick();
    chat.scrollTop = chat.scrollHeight;
  }

  function onscroll() {
    if (chat) stick = chat.scrollHeight - chat.scrollTop - chat.clientHeight < 40;
  }

  async function run(question: string, earlier: Turn[]) {
    const id = ++nextId;
    turns = [...earlier, { id, question, phase: 'searching', sources: [], text: '', error: null }];
    stick = true;
    follow();
    try {
      await startTurn(id, conversationId, question, earlier);
    } catch (e) {
      const turn = turns.find((t) => t.id === id);
      if (turn) apply(turn, { type: 'error', kind: 'internal', message: String(e), action: 'retry' });
    }
  }

  function ask(question: string) {
    if (!busy) run(question, turns);
  }

  function retry(turn: Turn) {
    const at = turns.indexOf(turn);
    if (at >= 0 && !busy) run(turn.question, turns.slice(0, at));
  }

  function stop() {
    if (!current || !busy) return;
    cancel(current.id).catch(() => {});
    current.phase = 'stopped';
  }

  function fresh() {
    stop();
    turns = [];
    conversationId = newConversationId();
    composer?.focus();
  }

  /** Shows a saved chat; asking from here continues it. */
  async function open(id: number) {
    if (id === conversationId && turns.length) return;
    try {
      const saved = await loadConversation(id);
      stop();
      nextId += saved.length + 1;
      turns = toTurns(saved, nextId - saved.length);
      conversationId = id;
      stick = true;
      await tick();
      if (chat) chat.scrollTop = chat.scrollHeight;
      composer?.focus();
    } catch (e) {
      conversations.error = String(e);
    }
  }

  async function remove(id: number) {
    if (id === conversationId) fresh();
    await conversations.remove(id);
  }

  function toggleSidebar() {
    sidebarOpen = !sidebarOpen;
    localStorage.setItem(SIDEBAR_KEY, sidebarOpen ? 'open' : 'collapsed');
  }

  function onkeydown(event: KeyboardEvent) {
    if (event.ctrlKey && event.key === ',') {
      event.preventDefault();
      settingsOpen = !settingsOpen;
    } else if (event.ctrlKey && event.key.toLowerCase() === 'n') {
      event.preventDefault();
      fresh();
    } else if (event.ctrlKey && event.key.toLowerCase() === 'b') {
      event.preventDefault();
      toggleSidebar();
    } else if (event.key === 'Escape' && busy && !settingsOpen) {
      event.preventDefault();
      stop();
    }
  }
</script>

<svelte:window {onkeydown} />

<div class="window">
  {#if sidebarOpen}
    <Sidebar current={conversationId} {settingsOpen} onnew={fresh} onopen={open} ondelete={remove}
      onsettings={() => (settingsOpen = !settingsOpen)} oncollapse={toggleSidebar} />
  {/if}
  <div class="pane">
  <header class="topbar" data-tauri-drag-region>
    {#if !sidebarOpen}
      <div class="left">
        <button class="icon" aria-label="Show sidebar" title="Show sidebar (Ctrl+B)" onclick={toggleSidebar}>
          <svg aria-hidden="true" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="4" width="18" height="16" rx="3"/><path d="M9 4v16"/></svg>
        </button>
        <button class="icon" aria-label="New chat" title="New chat (Ctrl+N)" onclick={fresh}>
          <svg aria-hidden="true" width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"><path d="M12 20h9"/><path d="M16.4 3.6a2.1 2.1 0 1 1 3 3L7 19l-4 1 1-4Z"/></svg>
        </button>
      </div>
    <button class="icon" class:open={settingsOpen} aria-label={settingsOpen ? 'Close settings' : 'Settings'}
      aria-expanded={settingsOpen} onclick={() => (settingsOpen = !settingsOpen)}>
      <svg aria-hidden="true" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"><path d="M12.22 2h-.44a2 2 0 0 0-2 2v.18a2 2 0 0 1-1 1.73l-.43.25a2 2 0 0 1-2 0l-.15-.08a2 2 0 0 0-2.73.73l-.22.38a2 2 0 0 0 .73 2.73l.15.1a2 2 0 0 1 1 1.72v.51a2 2 0 0 1-1 1.74l-.15.09a2 2 0 0 0-.73 2.73l.22.38a2 2 0 0 0 2.73.73l.15-.08a2 2 0 0 1 2 0l.43.25a2 2 0 0 1 1 1.73V20a2 2 0 0 0 2 2h.44a2 2 0 0 0 2-2v-.18a2 2 0 0 1 1-1.73l.43-.25a2 2 0 0 1 2 0l.15.08a2 2 0 0 0 2.73-.73l.22-.39a2 2 0 0 0-.73-2.73l-.15-.08a2 2 0 0 1-1-1.74v-.5a2 2 0 0 1 1-1.74l.15-.09a2 2 0 0 0 .73-2.73l-.22-.38a2 2 0 0 0-2.73-.73l-.15.08a2 2 0 0 1-2 0l-.43-.25a2 2 0 0 1-1-1.73V4a2 2 0 0 0-2-2z"/><circle cx="12" cy="12" r="3"/></svg>
    </button>
    {/if}
  </header>
  <main class="chat" bind:this={chat} {onscroll}>
    <div class="column">
      {#each turns as turn (turn.id)}
        <Answer {turn} onretry={() => retry(turn)} onsettings={() => (settingsOpen = true)} />
      {/each}
    </div>
  </main>
  <footer class="composer-row">
    <Composer bind:this={composer} onsend={ask} onstop={stop} {busy} followup={turns.length > 0} />
    <p class="hint">
      <span>Ctrl+K history · Ctrl+N new · Ctrl+, settings</span>
      <span class="bar" aria-hidden="true"></span>
      <span class="disclaimer">Lumen can make mistakes. Check the sources.</span>
    </p>
  </footer>
  </div>
  {#if settingsOpen}
    <Settings onclose={() => (settingsOpen = false)} />
  {/if}
</div>

<style>
  .pane { flex: 1; min-width: 0; display: flex; flex-direction: column; }
  .topbar { display: flex; align-items: center; justify-content: flex-end; min-height: 46px; padding: 6px 8px 0 0; }
  .left { display: flex; gap: 2px; margin-right: auto; }
  .icon {
    width: 40px; height: 40px; padding: 0; border: 0; border-radius: 999px;
    display: flex; align-items: center; justify-content: center;
    background: transparent; color: var(--muted); cursor: pointer;
  }
  .icon:hover { background: var(--hover); color: var(--fg); }
  .icon.open { background: var(--pill); color: var(--fg); }
  .chat { flex: 1 1 0; min-height: 0; overflow-y: auto; scrollbar-gutter: stable both-edges; }
  .column {
    width: min(720px, 100% - 48px); margin: 0 auto; padding: 4px 0 24px;
    display: flex; flex-direction: column; gap: 40px;
  }
  .composer-row { display: flex; flex-direction: column; align-items: center; padding: 18px 0 14px; }
  .hint { display: flex; align-items: center; gap: 12px; margin: 12px 0 0; font-size: 12.5px; color: var(--muted); }
  .bar { width: 1px; height: 12px; background: var(--muted); opacity: 0.4; }
  .disclaimer { opacity: 0.7; }
</style>
