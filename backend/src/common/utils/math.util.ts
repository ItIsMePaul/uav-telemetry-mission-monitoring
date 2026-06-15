export function average(values: Array<number | null | undefined>): number | null {
  const usable = values.filter((value): value is number => typeof value === 'number');

  if (usable.length === 0) {
    return null;
  }

  const total = usable.reduce((sum, value) => sum + value, 0);
  return Number((total / usable.length).toFixed(2));
}

export type SeverityName = 'INFO' | 'WARNING' | 'CRITICAL';

export function highestSeverity(severities: SeverityName[]): SeverityName | null {
  if (severities.includes('CRITICAL')) {
    return 'CRITICAL';
  }
  if (severities.includes('WARNING')) {
    return 'WARNING';
  }
  if (severities.includes('INFO')) {
    return 'INFO';
  }
  return null;
}
