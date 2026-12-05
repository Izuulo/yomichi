import { describe, expect, it, vi } from 'vitest';

vi.mock('@tauri-apps/api/core', () => ({ invoke: vi.fn() }));

import { earlierFiles, MAX_TOTAL_CHARS, sizeLabel, totalChars } from './attachments';

const f = (name: string, text = 'x') => ({ name, text });

describe('earlierFiles', () => {
  it('keeps the newest copy of each file, in order', () => {
    const turns = [{ files: [f('a.txt', 'old'), f('b.pdf')] }, { files: [] }, { files: [f('a.txt', 'new')] }];
    expect(earlierFiles(turns)).toEqual([f('b.pdf'), f('a.txt', 'new')]);
  });

  it('drops older files that no longer fit', () => {
    const big = 'y'.repeat(MAX_TOTAL_CHARS / 2);
    const turns = [{ files: [f('old.txt', big)] }, { files: [f('new.txt', big)] }];
    expect(earlierFiles(turns).map((x) => x.name)).toEqual(['old.txt', 'new.txt']);
    expect(earlierFiles(turns, 10).map((x) => x.name)).toEqual(['new.txt']);
  });

  it('copes with turns without files', () => {
    expect(earlierFiles([{}, { files: undefined }])).toEqual([]);
  });
});

describe('sizes', () => {
  it('adds up and labels', () => {
    expect(totalChars([f('a', 'abc'), f('b', 'de')])).toBe(5);
    expect(sizeLabel(950)).toBe('950 characters');
    expect(sizeLabel(4200)).toBe('4.2k characters');
    expect(sizeLabel(41_230)).toBe('41k characters');
  });
});
