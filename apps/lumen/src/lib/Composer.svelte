<script lang="ts">
  let { onsend }: { onsend: (question: string) => void } = $props();
  let value = $state('');
  const canSend = $derived(value.trim().length > 0);

  function submit(event: SubmitEvent) {
    event.preventDefault();
    if (!canSend) return;
    onsend(value.trim());
    value = '';
  }
</script>

<form class="composer" onsubmit={submit}>
  <label class="sr-only" for="ask">Ask Lumen</label>
  <input id="ask" bind:value placeholder="Ask anything" autocomplete="off" spellcheck="false" />
  <button type="submit" class="send" aria-label="Send" disabled={!canSend}>
    <svg aria-hidden="true" width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M14.536 21.686a.5.5 0 0 0 .937-.024l6.5-19a.496.496 0 0 0-.635-.635l-19 6.5a.5.5 0 0 0-.024.937l7.93 3.18a2 2 0 0 1 1.112 1.11z"/><path d="m21.854 2.147-10.94 10.939"/></svg>
  </button>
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
  }
  input {
    flex-grow: 1;
    min-width: 0;
    background: transparent;
    border: 0;
    outline: none;
    color: var(--fg);
    font: inherit;
  }
  input::placeholder { color: var(--muted); }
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
</style>
