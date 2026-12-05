import { describe, expect, it } from 'vitest';
import { groupByDay, newConversationId, toTurns, type Conversation, type SavedTurn } from './history';

const at = (y: number, m: number, d: number, h = 12) => new Date(y, m - 1, d, h).getTime() / 1000;
const chat = (id: number, updated_at: number): Conversation =>
  ({ id, title: `c${id}`, created_at: updated_at, updated_at, turns: 1 });

describe('groupByDay', () => {
  it('splits by local day and drops empty groups', () => {
    const now = new Date(2026, 11, 4, 9);
    const groups = groupByDay(
      [chat(1, at(2026, 12, 4, 0)), chat(2, at(2026, 12, 3, 23)), chat(3, at(2026, 12, 3, 0)), chat(4, at(2026, 11, 20))],
      now,
    );
    expect(groups.map((g) => [g.label, g.items.map((c) => c.id)])).toEqual([
      ['Today', [1]],
      ['Yesterday', [2, 3]],
      ['Earlier', [4]],
    ]);
    expect(groupByDay([chat(5, at(2026, 1, 1))], now).map((g) => g.label)).toEqual(['Earlier']);
    expect(groupByDay([], now)).toEqual([]);
  });

  it('handles the first of the month', () => {
    const groups = groupByDay([chat(1, at(2026, 11, 30))], new Date(2026, 11, 1, 8));
    expect(groups[0].label).toBe('Yesterday');
  });
});

describe('toTurns', () => {
  const base: SavedTurn = {
    position: 0, question: 'q', answer: 'a [1]', sources: [], status: 'done',
    error_kind: null, error_message: null, created_at: 0,
  };

  it('maps statuses to phases and numbers ids', () => {
    const turns = toTurns([base, { ...base, status: 'streaming' }, { ...base, status: 'stopped' }], 10);
    expect(turns.map((t) => [t.id, t.phase, t.error])).toEqual([[10, 'done', null], [11, 'stopped', null], [12, 'stopped', null]]);
    expect(turns[0].text).toBe('a [1]');
  });

  it('rebuilds error lines with the right button', () => {
    const [cut, key] = toTurns([
      { ...base, status: 'error', error_kind: 'cut_off', error_message: 'Answer cut off' },
      { ...base, status: 'error', error_kind: 'missing_key', error_message: 'Add your key' },
    ], 1);
    expect(cut.error).toEqual({ kind: 'cut_off', message: 'Answer cut off', action: 'retry' });
    expect(key.error?.action).toBe('settings');
  });
});

describe('newConversationId', () => {
  it('never repeats', () => {
    const ids = Array.from({ length: 50 }, newConversationId);
    expect(new Set(ids).size).toBe(50);
  });
});
