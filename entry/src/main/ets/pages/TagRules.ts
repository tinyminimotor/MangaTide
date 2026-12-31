// Explicit device rules are separate from the selected site's tag set.
export function highlights(liked: string[], watched: string[], muted: string[], blocked: string[], hidden: string[]): string[] {
  const disabled = new Set(blocked.concat(hidden));
  const quiet = new Set(muted);
  return Array.from(new Set(liked.concat(watched.filter((tag: string) => !quiet.has(tag)))))
    .filter((tag: string) => !disabled.has(tag));
}

export function blockedRow(tags: string[], blocked: Set<string>): boolean {
  return tags.some((tag: string) => blocked.has(tag.trim().toLowerCase()));
}

export function preferenceRows(pool: string[], query: string, dictionary: Map<string, string>, limit: number): string[] {
  const q = query.trim().toLowerCase();
  const matches: string[] = [];
  for (const tag of pool) {
    if (!q || tag.includes(q) || dictionary.get(tag)?.toLowerCase().includes(q)) { matches.push(tag); }
    if (matches.length >= limit) { break; }
  }
  return matches;
}

export function toggleRule(tags: string[], tag: string): string[] {
  return tags.includes(tag) ? tags.filter((value: string) => value !== tag) : [tag].concat(tags);
}
