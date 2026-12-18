/**
 * THUNDERBET ID Generator
 * Generates unique user IDs in format XNNN
 * X = consonant letter (B,C,D,F,G,H,J,K,L,M,N,P,Q,R,S,T,V,W,X,Y,Z)
 * N = digit from 2-9 (excludes 0 and 1)
 */

const supabase = require('./database.js');
const { normalizeKenyanPhone } = require('../utils/phoneUtils.js');

// Consonants only (no vowels A, E, I, O, U)
const CONSONANTS = 'BCDFGHJKLMNPQRSTVWXYZ';
// Digits 2-9 (no 0 or 1)
const DIGITS = '23456789';

/**
 * Generate a random THUNDERBET ID in format XNNN
 */
function generateRandomThunderbetId() {
  const letter = CONSONANTS[Math.floor(Math.random() * CONSONANTS.length)];
  const d1 = DIGITS[Math.floor(Math.random() * DIGITS.length)];
  const d2 = DIGITS[Math.floor(Math.random() * DIGITS.length)];
  const d3 = DIGITS[Math.floor(Math.random() * DIGITS.length)];
  return `${letter}${d1}${d2}${d3}`;
}

/**
 * Generate a unique THUNDERBET ID that doesn't already exist in the database.
 * Retries up to maxAttempts times to find a unique one.
 */
async function generateUniqueThunderbetId(maxAttempts = 20) {
  for (let attempt = 0; attempt < maxAttempts; attempt++) {
    const candidate = generateRandomThunderbetId();

    // Check if this ID already exists (case-insensitive)
    const { data, error } = await supabase
      .from('users')
      .select('id')
      .ilike('thunderbet_id', candidate)
      .limit(1);

    if (error) {
      console.warn(`⚠️ Error checking thunderbet_id uniqueness (attempt ${attempt + 1}):`, error.message);
      throw error;
    }

    if (!data || data.length === 0) {
      return candidate; // Unique!
    }

    console.log(`⚠️ THUNDERBET ID ${candidate} already taken, retrying...`);
  }

  // Fallback: extend to 5 chars (XNNNN) if all 4-char combos seem busy
  const letter = CONSONANTS[Math.floor(Math.random() * CONSONANTS.length)];
  const digits = Array.from({ length: 4 }, () => DIGITS[Math.floor(Math.random() * DIGITS.length)]).join('');
  return `${letter}${digits}`;
}

/**
 * Find a user by their THUNDERBET ID (case-insensitive).
 * Returns the user row or null.
 */
async function findUserByThunderbetId(thunderbetId) {
  if (!thunderbetId || typeof thunderbetId !== 'string') return null;

  const normalized = thunderbetId.trim().toUpperCase();
  if (!/^[A-Z]\d{3,5}$/.test(normalized)) return null;

  const { data, error } = await supabase
    .from('users')
    .select('*')
    .ilike('thunderbet_id', normalized)
    .limit(1);

  if (error) {
    console.error('Error finding user by thunderbet_id:', error.message);
    return null;
  }

  return (data && data.length > 0) ? data[0] : null;
}

/**
 * Find the single account connected to a Kenyan phone number.
 * Returns null when there is no match or when the phone is shared by multiple accounts.
 */
async function findUserByPhoneNumber(phoneNumber) {
  const normalized = normalizeKenyanPhone(phoneNumber);
  if (!normalized) return null;

  const { data, error } = await supabase
    .from('users')
    .select('*')
    .eq('phone_number', normalized)
    .limit(2);

  if (error) {
    console.error('Error finding user by phone number:', error.message);
    return null;
  }

  if (data && data.length > 1) {
    console.error(`Multiple accounts found for phone number ${normalized}; refusing phone fallback`);
    return null;
  }

  return data && data.length === 1 ? data[0] : null;
}

/**
 * Assign THUNDERBET IDs to all existing users who don't have one.
 * Call this once after adding the column.
 */
async function backfillThunderbetIds() {
  const { data: users, error } = await supabase
    .from('users')
    .select('id')
    .or('thunderbet_id.is.null');

  if (error) {
    console.error('Error fetching users without thunderbet_id:', error.message);
    return { success: false, error: error.message };
  }

  if (!users || users.length === 0) {
    console.log('✅ All users already have THUNDERBET IDs');
    return { success: true, updated: 0 };
  }

  let updated = 0;
  for (const user of users) {
    try {
      const newId = await generateUniqueThunderbetId();
      const { error: updateError } = await supabase
        .from('users')
        .update({ thunderbet_id: newId })
        .eq('id', user.id);

      if (updateError) {
        console.warn(`⚠️ Failed to assign thunderbet_id to user ${user.id}:`, updateError.message);
      } else {
        updated++;
      }
    } catch (err) {
      console.warn(`⚠️ Error assigning thunderbet_id to user ${user.id}:`, err.message);
    }
  }

  console.log(`✅ Backfilled ${updated} THUNDERBET IDs out of ${users.length} users`);
  return { success: true, updated, total: users.length };
}

module.exports = {
  generateRandomThunderbetId,
  generateUniqueThunderbetId,
  findUserByThunderbetId,
  findUserByPhoneNumber,
  backfillThunderbetIds,
};
