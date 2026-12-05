<script lang="ts">
  let { onsend, onstop, busy = false, followup = false }: {
    onsend: (question: string) => void;
    onstop: () => void;
    busy?: boolean;
    followup?: boolean;
  } = $props();
  let value = $state('');
  let input = $state<HTMLTextAreaElement>();
  const canSend = $derived(value.trim().length > 0 && !busy);
  /** More than one line shows: the box squares off a little so the text fits. */
  let tall = $state(false);

  function submit(event?: SubmitEvent) {
    event?.preventDefault();
    if (busy) return onstop();
    if (!canSend) return;
    onsend(value.trim());
    value = '';
  }

  /** Enter sends; Shift+Enter starts a new line. IME composition is left alone. */
  function onkeydown(event: KeyboardEvent) {
    if (event.key === 'Enter' && !event.shiftKey && !event.isComposing) {
      event.preventDefault();
      submit();
    }
  }

  /** Grows the box with its text, up to the max-height in the CSS, then scrolls. */
  function fit() {
    if (!input) return;
    input.style.height = 'auto';
    input.style.height = `${input.scrollHeight}px`;
    // Leave out the extra padding the tall box adds, or it would never shrink back.
    tall = input.scrollHeight - (tall ? 16 : 0) > 30;
  }

  $effect(() => {
    value;
    fit();
  });

  export function focus() {
    input?.focus();
  }
</script>

<form class="composer" class:tall onsubmit={submit}>
  <label class="sr-only" for="ask">Ask Lumen</label>
  <textarea id="ask" rows="1" bind:this={input} bind:value {onkeydown}
    placeholder={followup ? 'Ask a follow-up' : 'Ask anything'}
    autocomplete="off" spellcheck="false" title="Enter sends · Shift+Enter new line"></textarea>
  {#if busy}
    <button type="submit" class="send" aria-label="Stop (Esc)" title="Stop (Esc)">
      <span class="stop" aria-hidden="true"></span>
    </button>
  {:else}
    <button type="submit" class="send" aria-label="Send" disabled={!canSend}>
      <svg aria-hidden="true" width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M14.536 21.686a.5.5 0 0 0 .937-.024l6.5-19a.496.496 0 0 0-.635-.635l-19 6.5a.5.5 0 0 0-.024.937l7.93 3.18a2 2 0 0 1 1.112 1.11z"/><path d="m21.854 2.147-10.94 10.939"/></svg>
    </button>
  {/if}
</form>

<style>
  .composer {
    width: 62%;
    box-sizing: border-box;
    display: flex;
    align-items: center;
    gap: 12px;
    padding: 7px 7px 7px 22px;
    border-radius: 999px;
    background: var(--field);
    transition: border-radius 180ms var(--ease);
  }
  /* Several lines: rounder than a field, but no longer a full pill. Send stays at the bottom. */
  .composer.tall { border-radius: 24px; align-items: flex-end; }
  textarea {
    flex-grow: 1;
    min-width: 0;
    max-height: 168px;
    margin: 0;
    padding: 0;
    resize: none;
    overflow-y: auto;
    background: transparent;
    border: 0;
    outline: none;
    color: var(--fg);
    font: inherit;
    line-height: 22px;
    align-self: center;
  }
  .composer.tall textarea { align-self: stretch; padding: 8px 0; }
  textarea::placeholder { color: var(--muted); }
  .send {
    width: 38px;
    height: 38px;
    flex-shrink: 0;
    display: flex;
    align-items: center;
    justify-content: center;
    padding: 0;
    border: 0;
    border-radius: 999px;
    background: var(--primary);
    color: var(--ink);
    cursor: pointer;
  }
  .send svg { margin: 1px 0 0 -2px; }
  .send:disabled { opacity: 0.35; cursor: default; }
  .stop { width: 12px; height: 12px; background: var(--ink); border-radius: 2px; }
</style>
