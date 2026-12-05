<script lang="ts">
  import { conversations } from './conversations.svelte';
  import { groupByDay } from './history';

  let {
    mode,
    current,
    settingsOpen,
    onnew,
    onsettings,
    onopen,
    ondelete,
    ontoggle,
    onpointerenter,
    onpointerleave,
  }: {
    /** Docked beside the chat, sliding over it while the pointer is on it, or tucked away. */
    mode: 'open' | 'peek' | 'hidden';
    current: number;
    settingsOpen: boolean;
    onnew: () => void;
    onsettings: () => void;
    onopen: (id: number) => void;
    ondelete: (id: number) => void;
    ontoggle: () => void;
    onpointerenter: () => void;
    onpointerleave: () => void;
  } = $props();

  /** The chat asking "Delete this chat?", if any. */
  let confirming = $state<number | null>(null);

  const groups = $derived(groupByDay(conversations.list));

  function onkeydown(event: KeyboardEvent) {
    if (event.key === 'Escape' && confirming !== null) {
      event.stopPropagation();
      confirming = null;
    }
  }
</script>

<aside class="sidebar {mode}" aria-label="Chats" inert={mode === 'hidden'}
  {onpointerenter} {onpointerleave}>
  <div class="head" data-tauri-drag-region>
    <button class="icon" aria-label={mode === 'open' ? 'Hide sidebar' : 'Keep sidebar open'}
      title={mode === 'open' ? 'Hide sidebar (Ctrl+B)' : 'Keep open (Ctrl+B)'}
      aria-pressed={mode === 'open'} onclick={ontoggle}>
      <svg aria-hidden="true" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="4" width="18" height="16" rx="3"/><path d="M9 4v16"/></svg>
    </button>
  </div>

  <div class="actions">
    <button class="action" onclick={onnew}>
      <svg aria-hidden="true" width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"><path d="M12 20h9"/><path d="M16.4 3.6a2.1 2.1 0 1 1 3 3L7 19l-4 1 1-4Z"/></svg>
      <span>New chat</span><kbd>Ctrl+N</kbd>
    </button>
  </div>

  <div class="history" {onkeydown} role="presentation">
    {#each groups as group (group.label)}
      <section>
        <h2>{group.label}</h2>
        <ul>
          {#each group.items as chat (chat.id)}
            <li class="item" class:current={chat.id === current} class:confirming={confirming === chat.id}>
              {#if confirming === chat.id}
                <span class="ask">Delete this chat?</span>
                <button class="word danger" onclick={() => { confirming = null; ondelete(chat.id); }}>Delete</button>
                <!-- svelte-ignore a11y_autofocus -->
                <button class="word" autofocus onclick={() => (confirming = null)}>Cancel</button>
              {:else}
                <button class="open" aria-current={chat.id === current ? 'page' : undefined}
                  title={chat.title} onclick={() => onopen(chat.id)}>{chat.title}</button>
                <button class="remove" aria-label={`Delete “${chat.title}”`} title="Delete"
                  onclick={() => (confirming = chat.id)}>
                  <svg aria-hidden="true" width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M3 6h18"/><path d="M8 6V4h8v2"/><path d="m19 6-1 14H6L5 6"/></svg>
                </button>
              {/if}
            </li>
          {/each}
        </ul>
      </section>
    {/each}
    {#if conversations.loaded && !conversations.list.length && !conversations.error}
      <p class="empty">Your chats will show up here.</p>
    {/if}
    {#if conversations.error}<p class="error" role="alert">{conversations.error}</p>{/if}
  </div>

  <div class="actions foot">
    <button class="action" class:on={settingsOpen} aria-expanded={settingsOpen} onclick={onsettings}>
      <svg aria-hidden="true" width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"><path d="M12.22 2h-.44a2 2 0 0 0-2 2v.18a2 2 0 0 1-1 1.73l-.43.25a2 2 0 0 1-2 0l-.15-.08a2 2 0 0 0-2.73.73l-.22.38a2 2 0 0 0 .73 2.73l.15.1a2 2 0 0 1 1 1.72v.51a2 2 0 0 1-1 1.74l-.15.09a2 2 0 0 0-.73 2.73l.22.38a2 2 0 0 0 2.73.73l.15-.08a2 2 0 0 1 2 0l.43.25a2 2 0 0 1 1 1.73V20a2 2 0 0 0 2 2h.44a2 2 0 0 0 2-2v-.18a2 2 0 0 1 1-1.73l.43-.25a2 2 0 0 1 2 0l.15.08a2 2 0 0 0 2.73-.73l.22-.39a2 2 0 0 0-.73-2.73l-.15-.08a2 2 0 0 1-1-1.74v-.5a2 2 0 0 1 1-1.74l.15-.09a2 2 0 0 0 .73-2.73l-.22-.38a2 2 0 0 0-2.73-.73l-.15.08a2 2 0 0 1-2 0l-.43-.25a2 2 0 0 1-1-1.73V4a2 2 0 0 0-2-2z"/><circle cx="12" cy="12" r="3"/></svg>
      <span>Settings</span><kbd>Ctrl+,</kbd>
    </button>
  </div>
</aside>

<style>
  .sidebar {
    position: absolute; z-index: 8; top: 10px; bottom: 10px; left: 10px;
    width: 248px; box-sizing: border-box;
    display: flex; flex-direction: column; gap: 6px;
    padding: 6px 8px 8px 6px;
    border-radius: 12px;
    background: rgb(255 255 255 / 0.025);
    transition: transform 280ms var(--ease), opacity 220ms var(--ease),
      background 220ms var(--ease), box-shadow 220ms var(--ease);
  }
  /* Over the chat while peeking, so it needs its own frosted backing. */
  .sidebar.peek {
    background: var(--surface);
    -webkit-backdrop-filter: blur(28px) saturate(1.4); backdrop-filter: blur(28px) saturate(1.4);
    box-shadow: 0 12px 32px rgb(0 0 0 / 0.45), 0 0 0 1px rgb(255 255 255 / 0.06);
  }
  .sidebar.hidden { transform: translateX(calc(-100% - 16px)); opacity: 0; }
  @media (prefers-reduced-motion: reduce) { .sidebar { transition: none; } }
  .head { display: flex; padding: 0 0 2px; }
  .icon {
    width: 40px; height: 40px; padding: 0; border: 0; border-radius: 999px;
    display: flex; align-items: center; justify-content: center;
    background: transparent; color: var(--muted); cursor: pointer;
  }
  .icon:hover { background: var(--hover); color: var(--fg); }
  .actions { display: flex; flex-direction: column; gap: 2px; }
  .action {
    display: flex; align-items: center; gap: 10px; width: 100%;
    padding: 7px 10px; border: 0; border-radius: 8px;
    background: transparent; color: var(--text-2); cursor: pointer;
    font-size: 14px; text-align: left;
  }
  .foot { border-top: 1px solid var(--rule); padding-top: 6px; }
  .action span { flex: 1; }
  .action svg { color: var(--muted); }
  .action:hover, .action.on { background: var(--hover); color: var(--fg); }
  kbd { font: inherit; font-size: 11.5px; color: var(--muted); opacity: 0; transition: opacity 180ms var(--ease); }
  .action:hover kbd, .action:focus-visible kbd { opacity: 0.8; }
  .history { flex: 1; min-height: 0; overflow-y: auto; margin-top: 10px; padding-right: 2px; }
  section + section { margin-top: 14px; }
  h2 { margin: 0 0 4px; padding: 0 10px; font-size: 12px; font-weight: 500; color: var(--muted); opacity: 0.8; }
  ul { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 1px; }
  .item {
    position: relative; display: flex; align-items: center; gap: 8px;
    border-radius: 8px; min-height: 32px;
    transition: background 180ms var(--ease);
  }
  .item:hover { background: var(--hover); }
  .item.current { background: var(--pill); }
  .item.current .open { color: var(--fg); }
  .open {
    flex: 1; min-width: 0; padding: 6px 10px; border: 0; background: none; cursor: pointer;
    color: var(--text-2); font-size: 13.5px; text-align: left;
    white-space: nowrap; overflow: hidden; text-overflow: ellipsis;
  }
  .item:hover .open { color: var(--fg); }
  .item:hover .open, .item:focus-within .open {
    mask-image: linear-gradient(to right, #000 calc(100% - 36px), transparent calc(100% - 8px));
  }
  .remove {
    position: absolute; right: 4px; width: 26px; height: 26px; padding: 0; border: 0; border-radius: 6px;
    display: flex; align-items: center; justify-content: center;
    background: transparent; color: var(--muted); cursor: pointer; opacity: 0;
  }
  .item:hover .remove, .remove:focus-visible { opacity: 1; }
  .remove:hover { color: var(--danger); }
  .confirming { padding: 0 6px 0 10px; background: var(--hover); }
  .ask { flex: 1; font-size: 13px; color: var(--fg); white-space: nowrap; }
  .word { background: none; border: 0; padding: 4px 2px; color: var(--muted); cursor: pointer; font-size: 13px; }
  .word:hover { color: var(--fg); }
  .word.danger { color: var(--danger); }
  .word.danger:hover { color: var(--danger); text-decoration: underline; }
  .empty, .error { margin: 6px 10px; font-size: 12.5px; line-height: 1.45; color: var(--muted); }
  .error { color: var(--danger); }
  button:focus-visible { outline: 1px solid var(--link); outline-offset: -1px; }
</style>
