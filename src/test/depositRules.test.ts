import { describe, expect, it } from 'vitest';
import { DEFAULT_MIN_DEPOSIT_AMOUNT, validateDepositAmount } from '@/lib/depositRules';

describe('deposit rules', () => {
  it('allows deposits at the configured minimum', () => {
    expect(DEFAULT_MIN_DEPOSIT_AMOUNT).toBe(5);
    expect(validateDepositAmount(5)).toBe(true);
  });

  it('rejects invalid non-positive amounts', () => {
    expect(validateDepositAmount(0)).toBe(false);
    expect(validateDepositAmount(-1)).toBe(false);
    expect(validateDepositAmount(4)).toBe(false);
    expect(validateDepositAmount(Number.NaN)).toBe(false);
  });
});
