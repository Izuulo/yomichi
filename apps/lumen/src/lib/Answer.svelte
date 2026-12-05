<script lang="ts">
  import { openUrl } from '@tauri-apps/plugin-opener';
  import { domain, renderAnswer, withSources } from './render';
  import type { Turn } from './turns';

  let { turn, onretry, onsettings }: {
    turn: Turn;
    onretry: () => void;
    onsettings: () => void;
  } = $props();

  let copied = $state(false);
  let root = $state<HTMLElement>();
  const html = $derived(renderAnswer(turn.text, turn.sources.length));
  const streaming = $derived(turn.phase === 'writing');

  const meta = $derived.by(() => {
    const n = turn.sources.length;
    const searched = `Searched ${n} source${n === 1 ? '' : 's'}`;
    switch (turn.phase) {
      case 'searching': return 'Searching…';
      case 'writing': {
        const step = turn.text ? 'Writing answer' : 'Thinking…';
        // Small talk is answered without searching.
        return n ? `${searched} · ${step}` : step;
      }
      default: return n ? searched : '';
    }
  });

  function open(url: string) {
    openUrl(url).catch((e) => console.error('lumen: could not open link', e));
  }

  function onclick(event: MouseEvent) {
    const a = (event.target as HTMLElement).closest('a');
    if (!a) return;
    event.preventDefault();
    const n = a.dataset.source;
    if (n) {
      const item = root?.querySelector<HTMLElement>(`[data-n="${n}"]`);
      item?.scrollIntoView({ block: 'nearest', behavior: 'smooth' });
      item?.animate([{ background: 'var(--hover)' }, { background: 'transparent' }], { duration: 900 });
    } else if (/^https?:\/\//.test(a.href)) {
      open(a.href);
    }
  }

  async function copy() {
    await navigator.clipboard.writeText(withSources(turn.text, turn.sources));
    copied = true;
    setTimeout(() => (copied = false), 1400);
  }
</script>

<!-- Clicks come from the links inside, which Enter also activates. -->
<!-- svelte-ignore a11y_no_noninteractive_element_interactions, a11y_click_events_have_key_events -->
<article bind:this={root} {onclick}>
  <h2>{turn.question}</h2>
  {#if turn.files.length}
    <ul class="files" aria-label="Attached files">
      {#each turn.files as f (f.name)}
        <li title={f.name}>
          <svg aria-hidden="true" width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"><path d="M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8z"/><path d="M14 3v5h5"/></svg>
          <span>{f.name}</span>
        </li>
      {/each}
    </ul>
  {/if}
  {#if meta}<div class="meta" aria-live="polite">{meta}</div>{/if}

  {#if turn.text}
    <div class="answer" class:streaming>{@html html}</div>
  {:else if turn.phase === 'searching' || turn.phase === 'writing'}
    <div class="skeleton" aria-hidden="true"><span></span><span></span><span></span></div>
  {/if}

  {#if turn.phase === 'stopped'}
    <p class="status">Stopped</p>
  {:else if turn.error}
    <p class="status" role="alert">
      {turn.text && turn.error.kind === 'cut_off' ? 'Answer cut off' : turn.error.message}
      {#if turn.error.action === 'settings'}
        <button class="pill" onclick={onsettings}>Open settings</button>
      {:else if turn.error.action === 'retry'}
        <button class="pill" onclick={onretry}>Retry</button>
      {/if}
    </p>
  {/if}

  {#if turn.sources.length && turn.phase !== 'searching'}
    <ol class="sources" aria-label="Sources">
      {#each turn.sources as s, i (s.url)}
        <li data-n={i + 1}>
          <a href={s.url} title={s.url}>
            <span class="n">{i + 1}</span> · <span class="dom">{domain(s.url)}</span> — {s.title}
          </a>
        </li>
      {/each}
    </ol>
  {/if}

  {#if turn.phase === 'done' && turn.text}
    <div class="tools">
      <button class="tool" onclick={copy} title="Copy the answer with its source links">{copied ? 'Copied' : 'Copy'}</button>
    </div>
  {/if}
</article>

<style>
  article { display: flex; flex-direction: column; gap: 14px; }
  h2 { margin: 0; font-size: 15px; font-weight: 600; color: var(--fg); overflow-wrap: anywhere; white-space: pre-wrap; }
  .files { list-style: none; margin: -6px 0 0; padding: 0; display: flex; flex-wrap: wrap; gap: 6px; }
  .files li {
    display: flex; align-items: center; gap: 6px; max-width: 260px; padding: 3px 10px;
    border-radius: 8px; background: var(--pill); font-size: 12.5px; color: var(--text-2);
  }
  .files svg { flex-shrink: 0; color: var(--muted); }
  .files span { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .meta { margin-top: -4px; font-size: 13px; color: var(--muted); }
  .answer { color: var(--text-2); overflow-wrap: anywhere; }
  .answer :global(p) { margin: 0 0 0.8em; }
  .answer :global(:last-child) { margin-bottom: 0; }
  .answer :global(ul), .answer :global(ol) { margin: 0 0 0.8em; padding-left: 1.3em; }
  .answer :global(li) { margin: 0.2em 0; }
  .answer :global(strong) { color: var(--fg); font-weight: 600; }
  .answer :global(h1), .answer :global(h2), .answer :global(h3), .answer :global(h4) {
    margin: 1em 0 0.4em; font-size: 15px; font-weight: 600; color: var(--fg);
  }
  .answer :global(code) {
    font-family: ui-monospace, 'JetBrains Mono', monospace; font-size: 13px;
    background: var(--field); border-radius: 4px; padding: 1px 5px;
  }
  .answer :global(pre) { background: var(--field); border-radius: 8px; padding: 10px 12px; overflow-x: auto; }
  .answer :global(pre code) { background: none; padding: 0; }
  .answer :global(a) { color: var(--link); text-decoration: none; }
  .answer :global(a:hover) { text-decoration: underline; }
  .answer :global(.cite) { font-size: 12.5px; vertical-align: 1px; margin-left: 2px; }
  .answer :global(table) { border-collapse: collapse; margin: 0 0 0.8em; font-size: 14px; }
  .answer :global(th), .answer :global(td) { border-bottom: 1px solid var(--rule); padding: 4px 10px 4px 0; text-align: left; }
  .answer.streaming :global(> :last-child)::after {
    content: ''; display: inline-block; width: 2px; height: 17px; margin-left: 2px;
    background: var(--primary); vertical-align: -3px; animation: blink 1s steps(2) infinite;
  }
  @keyframes blink { to { opacity: 0; } }

  .skeleton { display: flex; flex-direction: column; gap: 10px; }
  .skeleton span { height: 12px; border-radius: 4px; background: var(--field); animation: pulse 1.6s var(--ease) infinite; }
  .skeleton span:nth-child(1) { width: 92%; }
  .skeleton span:nth-child(2) { width: 78%; animation-delay: 120ms; }
  .skeleton span:nth-child(3) { width: 54%; animation-delay: 240ms; }
  @keyframes pulse { 50% { opacity: 0.45; } }

  .status { margin: 0; display: flex; align-items: center; gap: 12px; font-size: 13.5px; color: var(--muted); }
  .pill {
    border: 0; border-radius: 999px; padding: 3px 14px; cursor: pointer;
    background: var(--pill); color: var(--fg); font-size: 13px;
  }
  .pill:hover { background: var(--hover); }

  .sources {
    list-style: none; margin: 0; padding: 12px 0 0; border-top: 1px solid var(--rule);
    display: flex; flex-direction: column; gap: 2px; font-size: 13px;
  }
  .sources li { border-radius: 6px; margin: 0 -6px; padding: 0 6px; }
  .sources a {
    display: block; color: var(--muted); text-decoration: none;
    white-space: nowrap; overflow: hidden; text-overflow: ellipsis;
  }
  .sources a:hover { color: var(--fg); }
  .sources .n { color: var(--link); font-variant-numeric: tabular-nums; }
  .sources .dom { color: var(--text-2); }

  .tools { display: flex; gap: 6px; margin-top: -4px; }
  .tool {
    background: none; border: 0; padding: 2px 8px; margin-left: -8px; border-radius: 6px;
    font-size: 12.5px; color: var(--muted); cursor: pointer;
  }
  .tool:hover { background: var(--hover); color: var(--fg); }
</style>
