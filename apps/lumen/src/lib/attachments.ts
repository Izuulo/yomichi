import { invoke } from '@tauri-apps/api/core';

/** A file attached to a question, already turned into text by the backend. */
export type Attachment = { name: string; text: string; truncated?: boolean };

/** Most files on one question. */
export const MAX_FILES = 8;
/** Most file text sent with one question, new and earlier files together, in characters. */
export const MAX_TOTAL_CHARS = 150_000;

/** What the file picker offers; anything else can still be dropped or pasted. */
export const ACCEPT = [
  '.pdf', '.docx', '.pptx', '.xlsx', '.xls', '.ods', '.odt', '.odp', '.epub', '.rtf',
  '.txt', '.md', '.markdown', '.csv', '.tsv', '.json', '.jsonl', '.yaml', '.yml', '.toml',
  '.xml', '.html', '.htm', '.log', '.ini', '.conf', '.env', '.sql', '.tex', '.srt', '.vtt',
  '.py', '.js', '.ts', '.tsx', '.jsx', '.svelte', '.vue', '.rs', '.go', '.java', '.kt',
  '.c', '.h', '.cpp', '.hpp', '.cs', '.rb', '.php', '.swift', '.sh', '.fish', '.zsh', '.lua',
  '.css', '.scss', '.r', '.dart', '.zig', '.nix', '.ipynb',
].join(',');

/** Reads a file through the backend, which knows PDFs, Office files and the like. */
export async function readAttachment(file: File): Promise<Attachment> {
  const bytes = new Uint8Array(await file.arrayBuffer());
  return invoke<Attachment>('read_attachment', bytes, {
    headers: { 'x-name': encodeURIComponent(file.name) },
  });
}

/**
 * Files from earlier turns that still go with a new question: newest copy of
 * each name, newest turns first, while they fit in what `used` leaves of the budget.
 */
export function earlierFiles(turns: { files?: Attachment[] }[], used = 0): Attachment[] {
  const seen = new Set<string>();
  const out: Attachment[] = [];
  let budget = MAX_TOTAL_CHARS - used;
  for (const turn of [...turns].reverse()) {
    for (const f of [...(turn.files ?? [])].reverse()) {
      if (seen.has(f.name)) continue;
      seen.add(f.name);
      if (f.text.length > budget) continue;
      budget -= f.text.length;
      out.unshift({ name: f.name, text: f.text });
    }
  }
  return out;
}

export const totalChars = (files: Attachment[]) => files.reduce((n, f) => n + f.text.length, 0);

/** "4.2k characters" style size for a chip's title. */
export function sizeLabel(chars: number) {
  return chars < 1000 ? `${chars} characters` : `${(chars / 1000).toFixed(chars < 10_000 ? 1 : 0)}k characters`;
}
