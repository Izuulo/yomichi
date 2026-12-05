<script lang="ts">
  import ModePicker from './ModePicker.svelte';
  import {
    ACCEPT, MAX_FILES, MAX_TOTAL_CHARS, readAttachment, sizeLabel, totalChars, type Attachment,
  } from './attachments';

  let { onsend, onstop, onsettings, busy = false, followup = false }: {
    onsend: (question: string, files: Attachment[]) => void;
    onstop: () => void;
    onsettings: () => void;
    busy?: boolean;
    followup?: boolean;
  } = $props();
  type Chip = { id: number; name: string } & (
    | { state: 'reading' }
    | { state: 'ready'; file: Attachment }
    | { state: 'error'; error: string }
  );

  let value = $state('');
  let input = $state<HTMLTextAreaElement>();
  let picker = $state<HTMLInputElement>();
  let chips = $state<Chip[]>([]);
  let nextChip = 0;
  const reading = $derived(chips.some((c) => c.state === 'reading'));
  const ready = $derived(chips.flatMap((c) => (c.state === 'ready' ? [c.file] : [])));
  const canSend = $derived(value.trim().length > 0 && !busy && !reading);
  /** More than one line shows: the box squares off a little so the text fits. */
  let tall = $state(false);

  function submit(event?: SubmitEvent) {
    event?.preventDefault();
    if (busy) return onstop();
    if (!canSend) return;
    onsend(value.trim(), ready);
    value = '';
    chips = [];
  }

  /** Reads files into chips; ones that can't be read show why. */
  export function addFiles(list: Iterable<File>) {
    for (const file of list) {
      const id = ++nextChip;
      if (chips.length >= MAX_FILES) {
        chips.push({ id, name: file.name, state: 'error', error: `Up to ${MAX_FILES} files at once` });
        continue;
      }
      chips.push({ id, name: file.name, state: 'reading' });
      readAttachment(file).then(
        (got) => {
          const others = totalChars(ready);
          settle(id, others + got.text.length > MAX_TOTAL_CHARS
            ? { state: 'error', error: 'Too much text with the other files' }
            : { state: 'ready', file: got });
        },
        (e) => settle(id, { state: 'error', error: String(e) }),
      );
    }
    input?.focus();
  }

  function settle(id: number, to: { state: 'ready'; file: Attachment } | { state: 'error'; error: string }) {
    const i = chips.findIndex((c) => c.id === id);
    if (i >= 0) chips[i] = { id, name: chips[i].name, ...to };
  }

  function remove(id: number) {
    chips = chips.filter((c) => c.id !== id);
    input?.focus();
  }

  function onpicked() {
    if (picker?.files) addFiles([...picker.files]);
    if (picker) picker.value = '';
  }

  function onpaste(event: ClipboardEvent) {
    const files = [...(event.clipboardData?.files ?? [])];
    if (!files.length) return;
    event.preventDefault();
    addFiles(files);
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

<form class="composer" class:tall={tall || chips.length > 0} class:multi={tall} onsubmit={submit}>
  {#if chips.length}
    <ul class="chips" aria-label="Attached files">
      {#each chips as c (c.id)}
        <li class="chip" class:bad={c.state === 'error'}
          title={c.state === 'error' ? c.error : c.state === 'ready' ? sizeLabel(c.file.text.length) + (c.file.truncated ? ', cut short' : '') : 'Reading…'}>
          <svg aria-hidden="true" width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"><path d="M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8z"/><path d="M14 3v5h5"/></svg>
          <span class="file">{c.name}</span>
          {#if c.state === 'reading'}<span class="sub">Reading…</span>
          {:else if c.state === 'error'}<span class="sub">{c.error}</span>
          {:else if c.file.truncated}<span class="sub">Cut short</span>{/if}
          <button type="button" class="x" aria-label={`Remove ${c.name}`} onclick={() => remove(c.id)}>
            <svg aria-hidden="true" width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.25" stroke-linecap="round"><path d="M6 6l12 12M18 6 6 18"/></svg>
          </button>
        </li>
      {/each}
    </ul>
  {/if}
  <div class="row">
  <input bind:this={picker} type="file" multiple accept={ACCEPT} class="sr-only" tabindex="-1"
    aria-hidden="true" onchange={onpicked} />
  <button type="button" class="attach" aria-label="Attach files" title="Attach files"
    onclick={() => picker?.click()}>
    <svg aria-hidden="true" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"><path d="m21.44 11.05-9.19 9.19a6 6 0 0 1-8.49-8.49l8.57-8.57A4 4 0 1 1 18 8.84l-8.59 8.57a2 2 0 0 1-2.83-2.83l8.49-8.48"/></svg>
  </button>
  <label class="sr-only" for="ask">Ask Lumen</label>
  <textarea id="ask" rows="1" bind:this={input} bind:value {onkeydown} {onpaste}
    placeholder={followup ? 'Ask a follow-up' : 'Ask anything'}
    autocomplete="off" spellcheck="false" title="Enter sends · Shift+Enter new line"></textarea>
  <ModePicker {onsettings} />
  {#if busy}
    <button type="submit" class="send" aria-label="Stop (Esc)" title="Stop (Esc)">
      <span class="stop" aria-hidden="true"></span>
    </button>
  {:else}
    <button type="submit" class="send" aria-label="Send" disabled={!canSend}>
      <svg aria-hidden="true" width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M14.536 21.686a.5.5 0 0 0 .937-.024l6.5-19a.496.496 0 0 0-.635-.635l-19 6.5a.5.5 0 0 0-.024.937l7.93 3.18a2 2 0 0 1 1.112 1.11z"/><path d="m21.854 2.147-10.94 10.939"/></svg>
    </button>
  {/if}
  </div>
</form>

<style>
  .composer {
    width: 62%;
    box-sizing: border-box;
    padding: 7px 7px 7px 10px;
    border-radius: 999px;
    background: var(--field);
    transition: border-radius 180ms var(--ease);
  }
  .row { display: flex; align-items: center; gap: 6px; }
  /* Several lines or files: rounder than a field, but no longer a full pill. Send stays at the bottom. */
  .composer.tall { border-radius: 24px; }
  .composer.tall .row { align-items: flex-end; }
  .attach {
    width: 34px; height: 34px; flex-shrink: 0; padding: 0; border: 0; border-radius: 999px;
    display: flex; align-items: center; justify-content: center;
    background: none; color: var(--muted); cursor: pointer;
  }
  .composer.tall .attach { margin-bottom: 2px; }
  .attach:hover { background: var(--hover); color: var(--fg); }
  .attach:focus-visible, .x:focus-visible { outline: 1px solid var(--link); outline-offset: -1px; }
  .chips { list-style: none; margin: 0; padding: 4px 0 8px 4px; display: flex; flex-wrap: wrap; gap: 6px; }
  .chip {
    display: flex; align-items: center; gap: 6px; max-width: 100%; box-sizing: border-box;
    padding: 5px 4px 5px 10px; border-radius: 10px; background: var(--pill);
    font-size: 12.5px; color: var(--text-2);
  }
  .chip svg { flex-shrink: 0; color: var(--muted); }
  .file { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; max-width: 220px; }
  .sub { color: var(--muted); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; max-width: 260px; }
  .chip.bad .sub { color: var(--danger); }
  .x {
    width: 20px; height: 20px; padding: 0; border: 0; border-radius: 999px; flex-shrink: 0;
    display: flex; align-items: center; justify-content: center;
    background: none; color: var(--muted); cursor: pointer;
  }
  .x:hover { background: var(--hover); color: var(--fg); }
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
  .composer.multi textarea { align-self: stretch; padding: 8px 0; }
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
