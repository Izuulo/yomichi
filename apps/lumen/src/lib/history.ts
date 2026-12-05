import { invoke } from '@tauri-apps/api/core';
import type { Source, Turn, TurnError } from './turns';

/** One saved chat, as the history list shows it. Times are unix seconds. */
export type Conversation = {
  id: number;
  title: string;
  created_at: number;
  updated_at: number;
  turns: number;
};

/** A saved turn, as `load_conversation` returns it. */
export type SavedTurn = {
  position: number;
  question: string;
  answer: string;
  sources: Source[];
  status: 'streaming' | 'done' | 'stopped' | 'error';
  error_kind: string | null;
  error_message: string | null;
  created_at: number;
};

export const listConversations = () => invoke<Conversation[]>('list_conversations');
export const loadConversation = (id: number) => invoke<SavedTurn[]>('load_conversation', { id });
export const deleteConversation = (id: number) => invoke<void>('delete_conversation', { id });
export const renameConversation = (id: number, title: string) =>
  invoke<void>('rename_conversation', { id, title });

/** Error kinds whose fix is in settings rather than asking again. */
const SETTINGS_KINDS = new Set(['missing_key', 'rejected', 'forbidden', 'tier', 'unknown_model', 'not_built']);

/** Turns a saved chat back into window turns, numbering them from `firstId`. */
export function toTurns(saved: SavedTurn[], firstId: number): Turn[] {
  return saved.map((t, i) => {
    const error: TurnError | null = t.status === 'error'
      ? {
          kind: t.error_kind ?? 'internal',
          message: t.error_message ?? 'Something went wrong',
          action: SETTINGS_KINDS.has(t.error_kind ?? '') ? 'settings' : 'retry',
        }
      : null;
    return {
      id: firstId + i,
      question: t.question,
      // A turn still streaming in the database was cut short.
      phase: t.status === 'streaming' ? 'stopped' : t.status,
      sources: Array.isArray(t.sources) ? t.sources : [],
      text: t.answer,
      error,
    };
  });
}

export type Group = { label: 'Today' | 'Yesterday' | 'Earlier'; items: Conversation[] };

function dayStart(d: Date) {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();
}

/** Splits a newest-first list into Today, Yesterday and Earlier by local date, dropping empty groups. */
export function groupByDay(list: Conversation[], now: Date = new Date()): Group[] {
  const today = dayStart(now);
  const yesterday = dayStart(new Date(now.getFullYear(), now.getMonth(), now.getDate() - 1));
  const groups: Group[] = [
    { label: 'Today', items: [] },
    { label: 'Yesterday', items: [] },
    { label: 'Earlier', items: [] },
  ];
  for (const c of list) {
    const at = c.updated_at * 1000;
    groups[at >= today ? 0 : at >= yesterday ? 1 : 2].items.push(c);
  }
  return groups.filter((g) => g.items.length);
}

let lastId = 0;
/** A fresh conversation id: milliseconds now, never repeating within a run. */
export function newConversationId() {
  lastId = Math.max(Date.now(), lastId + 1);
  return lastId;
}
