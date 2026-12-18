-- ======================================================================
-- THUNDERBET COMPLETE DATABASE SETUP
-- Consolidated from every SQL file in this project.
-- Run once in Supabase SQL Editor.
--
-- SOURCE COVERAGE (31 SQL files):
--   supabase-schema-fresh.sql: base schema
--   supabase-schema.sql: extra functions/settings merged; custom-auth RLS
--     policies intentionally not enabled because the base schema disables RLS
--   supabase_migration.sql: equivalent fund_transfers schema merged
--   supabase_fix_rls.sql: included
--   admin-user-insert.sql, insert-admin-user.sql, INSERT_ADMIN_USER.sql,
--     add-admins.sql: merged admin seed
--   add-game-northern-storm.sql: included
--   add-thunderbet-id-column.sql: included
--   MANUAL_CLEANUP_SQL.sql: preserved as optional commented cleanup
--   migrations/*.sql: all 20 migration files included
-- ======================================================================

BEGIN;

-- ======================================================================
-- SOURCE: supabase-schema-fresh.sql
-- ======================================================================
-- THUNDERBET - Comprehensive Supabase Database Schema (Fresh Start)
-- This schema handles all user data, bets, games, transactions, and admin operations
-- All changes via admin panel sync to database and reflect on user side in real-time

-- ==================== ENUMS ====================

DO $$ BEGIN
  CREATE TYPE user_role AS ENUM ('user', 'admin');
EXCEPTION WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
  CREATE TYPE game_status AS ENUM ('upcoming', 'live', 'finished', 'cancelled');
EXCEPTION WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
  CREATE TYPE bet_status AS ENUM ('Open', 'Won', 'Lost', 'Void', 'Closed');
EXCEPTION WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
  CREATE TYPE transaction_status AS ENUM ('pending', 'completed', 'failed', 'cancelled');
EXCEPTION WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
  CREATE TYPE transaction_type AS ENUM ('deposit', 'withdrawal', 'bet_placement', 'bet_payout', 'admin_adjustment');
EXCEPTION WHEN duplicate_object THEN null;
END $$;

-- ==================== USERS TABLE ====================
CREATE TABLE IF NOT EXISTS users (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  username TEXT UNIQUE NOT NULL,
  phone_number TEXT UNIQUE NOT NULL,
  password TEXT NOT NULL,
  email TEXT UNIQUE,
  account_balance DECIMAL(15,2) DEFAULT 0.00,
  deposited_balance DECIMAL(15,2) DEFAULT 0.00,
  winnings_balance DECIMAL(15,2) DEFAULT 0.00,
  total_bets INTEGER DEFAULT 0,
  total_winnings DECIMAL(15,2) DEFAULT 0.00,
  is_admin BOOLEAN DEFAULT FALSE,
  is_verified BOOLEAN DEFAULT FALSE,
  verified_at TIMESTAMP NULL,
  withdrawal_activated BOOLEAN DEFAULT FALSE,
  withdrawal_activation_date TIMESTAMP NULL,
  role user_role DEFAULT 'user',
  status TEXT DEFAULT 'active',
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW(),
  last_login_at TIMESTAMP NULL,
  deleted_at TIMESTAMP NULL
);

-- ==================== GAMES TABLE ====================
CREATE TABLE IF NOT EXISTS games (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  game_id TEXT UNIQUE NOT NULL,
  league TEXT NOT NULL,
  home_team TEXT NOT NULL,
  away_team TEXT NOT NULL,
  home_odds DECIMAL(6,2) NOT NULL,
  draw_odds DECIMAL(6,2) NOT NULL,
  away_odds DECIMAL(6,2) NOT NULL,
  status game_status DEFAULT 'upcoming',
  time TEXT,
  home_score INTEGER DEFAULT NULL,
  away_score INTEGER DEFAULT NULL,
  minute INTEGER DEFAULT 0,
  is_kickoff_started BOOLEAN DEFAULT FALSE,
  kickoff_start_time TIMESTAMP NULL,
  game_paused BOOLEAN DEFAULT FALSE,
  kickoff_paused_at TIMESTAMP NULL,
  is_halftime BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW(),
  finished_at TIMESTAMP NULL
);

-- ==================== MARKETS TABLE ====================
CREATE TABLE IF NOT EXISTS markets (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  game_id UUID NOT NULL REFERENCES games(id) ON DELETE CASCADE,
  market_type TEXT NOT NULL,
  market_key TEXT NOT NULL,
  odds DECIMAL(8,2) NOT NULL,
  is_settled BOOLEAN DEFAULT FALSE,
  settled_at TIMESTAMP NULL,
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW(),
  UNIQUE(game_id, market_key)
);

-- ==================== BETS TABLE ====================
CREATE TABLE IF NOT EXISTS bets (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  bet_id TEXT UNIQUE NOT NULL,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  stake DECIMAL(15,2) NOT NULL,
  potential_win DECIMAL(15,2) NOT NULL,
  total_odds DECIMAL(10,2) NOT NULL,
  status bet_status DEFAULT 'Open',
  placed_at TIMESTAMP DEFAULT NOW(),
  settled_at TIMESTAMP NULL,
  bet_date TEXT,
  bet_time TEXT,
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW()
);

-- ==================== BET SELECTIONS TABLE ====================
CREATE TABLE IF NOT EXISTS bet_selections (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  bet_id UUID NOT NULL REFERENCES bets(id) ON DELETE CASCADE,
  game_id UUID NOT NULL REFERENCES games(id) ON DELETE CASCADE,
  market_key TEXT NOT NULL,
  market_type TEXT NOT NULL,
  market_label TEXT NOT NULL,
  home_team TEXT NOT NULL,
  away_team TEXT NOT NULL,
  odds DECIMAL(8,2) NOT NULL,
  outcome TEXT DEFAULT 'pending',
  result BOOLEAN NULL,
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW()
);

-- ==================== TRANSACTIONS TABLE ====================
CREATE TABLE IF NOT EXISTS transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  transaction_id TEXT UNIQUE,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  bet_id UUID REFERENCES bets(id) ON DELETE SET NULL,
  type transaction_type NOT NULL,
  amount DECIMAL(15,2) NOT NULL,
  balance_before DECIMAL(15,2),
  balance_after DECIMAL(15,2),
  status transaction_status DEFAULT 'pending',
  method TEXT DEFAULT 'M-Pesa STK Push',
  phone_number TEXT,
  external_reference TEXT,
  checkout_request_id TEXT,
  mpesa_receipt TEXT,
  description TEXT,
  admin_notes TEXT,
  completed_by UUID REFERENCES users(id) ON DELETE SET NULL,
  created_at TIMESTAMP DEFAULT NOW(),
  completed_at TIMESTAMP NULL,
  failed_at TIMESTAMP NULL,
  updated_at TIMESTAMP DEFAULT NOW()
);

-- ==================== PAYMENTS TABLE ====================
CREATE TABLE IF NOT EXISTS payments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  payment_id TEXT UNIQUE NOT NULL,
  transaction_id UUID NOT NULL REFERENCES transactions(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  amount DECIMAL(15,2) NOT NULL,
  phone_number TEXT NOT NULL,
  status TEXT DEFAULT 'pending',
  external_reference TEXT UNIQUE,
  mpesa_receipt TEXT,
  result_code TEXT,
  result_description TEXT,
  is_activation BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMP DEFAULT NOW(),
  sent_at TIMESTAMP NULL,
  completed_at TIMESTAMP NULL,
  failed_at TIMESTAMP NULL,
  updated_at TIMESTAMP DEFAULT NOW()
);

-- ==================== ADMIN LOGS TABLE ====================
CREATE TABLE IF NOT EXISTS admin_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_id UUID NOT NULL REFERENCES users(id) ON DELETE SET NULL,
  action TEXT NOT NULL,
  target_type TEXT NOT NULL,
  target_id UUID NOT NULL,
  changes JSONB,
  description TEXT,
  ip_address TEXT,
  created_at TIMESTAMP DEFAULT NOW()
);

-- ==================== BALANCE HISTORY TABLE ====================
CREATE TABLE IF NOT EXISTS balance_history (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  balance_before DECIMAL(15,2) NOT NULL,
  balance_after DECIMAL(15,2) NOT NULL,
  change DECIMAL(15,2) NOT NULL,
  reason TEXT NOT NULL,
  reference_id UUID,
  created_by TEXT,
  created_at TIMESTAMP DEFAULT NOW()
);

-- ==================== SETTINGS TABLE ====================
CREATE TABLE IF NOT EXISTS settings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  setting_key TEXT UNIQUE NOT NULL,
  setting_value TEXT NOT NULL,
  data_type TEXT,
  description TEXT,
  is_editable BOOLEAN DEFAULT TRUE,
  updated_by UUID REFERENCES users(id) ON DELETE SET NULL,
  updated_at TIMESTAMP DEFAULT NOW(),
  created_at TIMESTAMP DEFAULT NOW()
);

-- ==================== SESSION TABLE ====================
CREATE TABLE IF NOT EXISTS sessions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  token TEXT UNIQUE NOT NULL,
  expires_at TIMESTAMP NOT NULL,
  created_at TIMESTAMP DEFAULT NOW(),
  last_activity_at TIMESTAMP DEFAULT NOW(),
  ip_address TEXT,
  user_agent TEXT
);

-- ==================== ANNOUNCEMENTS TABLE ====================
CREATE TABLE IF NOT EXISTS announcements (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  title TEXT NOT NULL,
  content TEXT NOT NULL,
  type TEXT DEFAULT 'info',
  is_active BOOLEAN DEFAULT TRUE,
  created_by UUID NOT NULL REFERENCES users(id),
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW(),
  published_at TIMESTAMP,
  expires_at TIMESTAMP NULL
);

-- ==================== INDEXES ====================

CREATE INDEX IF NOT EXISTS idx_users_username ON users(username);
CREATE INDEX IF NOT EXISTS idx_users_phone ON users(phone_number);
CREATE INDEX IF NOT EXISTS idx_users_is_admin ON users(is_admin);
CREATE INDEX IF NOT EXISTS idx_users_status ON users(status);
CREATE INDEX IF NOT EXISTS idx_users_created_at ON users(created_at);
CREATE INDEX IF NOT EXISTS idx_games_status ON games(status);
CREATE INDEX IF NOT EXISTS idx_games_league ON games(league);
CREATE INDEX IF NOT EXISTS idx_games_created_at ON games(created_at);
CREATE INDEX IF NOT EXISTS idx_markets_game_id ON markets(game_id);
CREATE INDEX IF NOT EXISTS idx_markets_market_type ON markets(market_type);
CREATE INDEX IF NOT EXISTS idx_bets_user_status ON bets(user_id, status);
CREATE INDEX IF NOT EXISTS idx_bets_created_at ON bets(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_bet_selections_outcome ON bet_selections(outcome);
CREATE INDEX IF NOT EXISTS idx_transactions_user_type ON transactions(user_id, type);
CREATE INDEX IF NOT EXISTS idx_transactions_created_at ON transactions(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_payments_completed_at ON payments(completed_at);

-- ==================== FUNCTIONS ====================

CREATE OR REPLACE FUNCTION update_user_balance(
  p_user_id UUID,
  p_amount DECIMAL,
  p_reason TEXT
)
RETURNS DECIMAL AS $$
DECLARE
  v_old_balance DECIMAL;
  v_new_balance DECIMAL;
BEGIN
  SELECT account_balance INTO v_old_balance FROM users WHERE id = p_user_id;
  v_new_balance := v_old_balance + p_amount;
  UPDATE users
  SET account_balance = v_new_balance, updated_at = NOW()
  WHERE id = p_user_id;
  RETURN v_new_balance;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION log_admin_action(
  p_admin_id UUID,
  p_action TEXT,
  p_target_type TEXT,
  p_target_id UUID,
  p_changes JSONB
)
RETURNS UUID AS $$
DECLARE
  v_log_id UUID;
BEGIN
  INSERT INTO admin_logs (admin_id, action, target_type, target_id, changes)
  VALUES (p_admin_id, p_action, p_target_type, p_target_id, p_changes)
  RETURNING id INTO v_log_id;
  RETURN v_log_id;
END;
$$ LANGUAGE plpgsql;

-- ==================== TRIGGERS ====================

CREATE OR REPLACE FUNCTION update_user_timestamp()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DO $$ BEGIN
  CREATE TRIGGER trigger_users_update
  BEFORE UPDATE ON users
  FOR EACH ROW
  EXECUTE FUNCTION update_user_timestamp();
EXCEPTION WHEN duplicate_object THEN null;
END $$;

CREATE OR REPLACE FUNCTION update_game_timestamp()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DO $$ BEGIN
  CREATE TRIGGER trigger_games_update
  BEFORE UPDATE ON games
  FOR EACH ROW
  EXECUTE FUNCTION update_game_timestamp();
EXCEPTION WHEN duplicate_object THEN null;
END $$;

CREATE OR REPLACE FUNCTION update_bet_timestamp()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DO $$ BEGIN
  CREATE TRIGGER trigger_bets_update
  BEFORE UPDATE ON bets
  FOR EACH ROW
  EXECUTE FUNCTION update_bet_timestamp();
EXCEPTION WHEN duplicate_object THEN null;
END $$;

CREATE OR REPLACE FUNCTION auto_update_transaction_completed()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.status = 'completed' AND OLD.status != 'completed' THEN
    NEW.completed_at = NOW();
  END IF;
  IF NEW.status = 'failed' AND OLD.status != 'failed' THEN
    NEW.failed_at = NOW();
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DO $$ BEGIN
  CREATE TRIGGER trigger_transaction_completion
  BEFORE UPDATE ON transactions
  FOR EACH ROW
  EXECUTE FUNCTION auto_update_transaction_completed();
EXCEPTION WHEN duplicate_object THEN null;
END $$;

-- ==================== ROW LEVEL SECURITY (RLS) ====================
-- DISABLED: Custom authentication used (phone + password), not Supabase Auth
-- Backend service role can access all tables without RLS restrictions
-- This allows the backend API to work with custom authentication

-- Disable RLS on all tables since we use custom auth with backend service role
ALTER TABLE users DISABLE ROW LEVEL SECURITY;
ALTER TABLE games DISABLE ROW LEVEL SECURITY;
ALTER TABLE markets DISABLE ROW LEVEL SECURITY;
ALTER TABLE bets DISABLE ROW LEVEL SECURITY;
ALTER TABLE bet_selections DISABLE ROW LEVEL SECURITY;
ALTER TABLE transactions DISABLE ROW LEVEL SECURITY;
ALTER TABLE payments DISABLE ROW LEVEL SECURITY;
ALTER TABLE admin_logs DISABLE ROW LEVEL SECURITY;
ALTER TABLE balance_history DISABLE ROW LEVEL SECURITY;
ALTER TABLE sessions DISABLE ROW LEVEL SECURITY;
ALTER TABLE announcements DISABLE ROW LEVEL SECURITY;
ALTER TABLE settings DISABLE ROW LEVEL SECURITY;

-- ==================== VIEWS ====================

CREATE OR REPLACE VIEW active_bets AS
SELECT
  b.id,
  b.bet_id,
  b.user_id,
  u.username,
  b.stake,
  b.potential_win,
  b.total_odds,
  b.status,
  COUNT(bs.id) as selections_count,
  b.placed_at,
  b.created_at
FROM bets b
LEFT JOIN bet_selections bs ON b.id = bs.bet_id
LEFT JOIN users u ON b.user_id = u.id
WHERE b.status = 'Open'
GROUP BY b.id, b.bet_id, b.user_id, u.username, b.stake, b.potential_win, b.total_odds, b.status, b.placed_at, b.created_at;

CREATE OR REPLACE VIEW user_balance_summary AS
SELECT
  u.id,
  u.username,
  u.account_balance,
  u.total_bets,
  u.total_winnings,
  COUNT(DISTINCT b.id) as active_bets_count,
  COALESCE(SUM(CASE WHEN b.status = 'Won' THEN b.potential_win ELSE 0 END), 0) as pending_winnings
FROM users u
LEFT JOIN bets b ON u.id = b.user_id AND b.status = 'Open'
WHERE u.deleted_at IS NULL
GROUP BY u.id, u.username, u.account_balance, u.total_bets, u.total_winnings;

CREATE OR REPLACE VIEW transaction_summary AS
SELECT
  u.id,
  u.username,
  COUNT(t.id) as total_transactions,
  SUM(CASE WHEN t.type = 'deposit' THEN t.amount ELSE 0 END) as total_deposits,
  SUM(CASE WHEN t.type = 'withdrawal' THEN t.amount ELSE 0 END) as total_withdrawals,
  SUM(CASE WHEN t.type = 'bet_placement' THEN t.amount ELSE 0 END) as total_bet_stakes,
  SUM(CASE WHEN t.type = 'bet_payout' THEN t.amount ELSE 0 END) as total_payouts
FROM users u
LEFT JOIN transactions t ON u.id = t.user_id AND t.status = 'completed'
WHERE u.deleted_at IS NULL
GROUP BY u.id, u.username;

-- ==================== INITIAL DATA ====================

INSERT INTO settings (setting_key, setting_value, data_type, description)
VALUES
('bets_max_number', '15', 'number', 'Maximum number of bets per slip'),
('stake_minimum', '100', 'number', 'Minimum stake in KES'),
('stake_maximum', '500000', 'number', 'Maximum stake in KES'),
('withdrawal_minimum', '500', 'number', 'Minimum withdrawal amount'),
('deposit_minimum', '100', 'number', 'Minimum deposit amount'),
('bet_settlement_timeout', '600', 'number', 'Bet settlement polling timeout in seconds'),
('max_odds_multiplier', '10', 'number', 'Maximum odds multiplier for a single bet'),
('maintenance_mode', 'false', 'boolean', 'Site maintenance mode'),
('auto_settle_bets', 'true', 'boolean', 'Auto settle bets when game finishes'),
('payhero_api_key', '', 'string', 'PayHero API Key'),
('payhero_api_secret', '', 'string', 'PayHero API Secret')
ON CONFLICT (setting_key) DO NOTHING;

-- ==================== GRANT PERMISSIONS ====================

GRANT USAGE ON SCHEMA public TO authenticated;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO authenticated;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO service_role;
GRANT ALL PRIVILEGES ON ALL FUNCTIONS IN SCHEMA public TO service_role;


-- ======================================================================
-- SOURCE: migrations\add_ban_columns.sql
-- ======================================================================
-- Migration: Add is_banned column to users table
-- This allows admins to ban users from the platform

ALTER TABLE users ADD COLUMN IF NOT EXISTS is_banned BOOLEAN DEFAULT FALSE;
ALTER TABLE users ADD COLUMN IF NOT EXISTS banned_at TIMESTAMP NULL;
ALTER TABLE users ADD COLUMN IF NOT EXISTS ban_reason TEXT NULL;

-- Create index for efficient ban status queries
CREATE INDEX IF NOT EXISTS idx_users_is_banned ON users(is_banned);
CREATE INDEX IF NOT EXISTS idx_users_banned_at ON users(banned_at);

-- Verify columns were added
SELECT column_name, data_type FROM information_schema.columns
WHERE table_name = 'users' AND column_name IN ('is_banned', 'banned_at', 'ban_reason');


-- ======================================================================
-- SOURCE: migrations\add_split_balances.sql
-- ======================================================================
-- Migration: Add split balances (stakeable and withdrawable)
-- Description: Split account_balance into stakeable_balance (deposits) and withdrawable_balance (winnings)

-- Migration transaction wrapper removed; master transaction controls this.

-- Add new balance columns
ALTER TABLE users
ADD COLUMN IF NOT EXISTS stakeable_balance NUMERIC DEFAULT 0,
ADD COLUMN IF NOT EXISTS withdrawable_balance NUMERIC DEFAULT 0;

-- Migrate existing data: split current account_balance 50/50 as initial migration
-- (In production, you might want to put all existing balance into stakeable_balance)
UPDATE users
SET
  stakeable_balance = account_balance,
  withdrawable_balance = 0
WHERE stakeable_balance = 0 AND withdrawable_balance = 0;

-- Add comment for clarity
COMMENT ON COLUMN users.stakeable_balance IS 'Amount available for betting (from deposits)';
COMMENT ON COLUMN users.withdrawable_balance IS 'Amount available for withdrawal (from winnings)';

-- End split balances migration.


-- ======================================================================
-- SOURCE: add-thunderbet-id-column.sql
-- ======================================================================
-- Add thunderbet_id column to users table for offline M-Pesa deposits
-- Format: XNNN where X = consonant (no vowels), N = digit 2-9

-- Add the column
ALTER TABLE users ADD COLUMN IF NOT EXISTS thunderbet_id TEXT UNIQUE;

-- Create index for fast lookups (case-insensitive)
CREATE INDEX IF NOT EXISTS idx_users_thunderbet_id ON users(UPPER(thunderbet_id));


-- ======================================================================
-- SOURCE: migrations\rename_account_id_to_thunderbet_id.sql
-- ======================================================================
-- Rename the legacy account identifier column for the THUNDERBET rebrand.
-- Run this migration once against the production Supabase database.

DO $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'users'
      AND column_name = 'betnexa_id'
  ) AND NOT EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'users'
      AND column_name = 'thunderbet_id'
  ) THEN
    ALTER TABLE public.users RENAME COLUMN betnexa_id TO thunderbet_id;
  ELSIF EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'users'
      AND column_name = 'betnexa_id'
  ) AND EXISTS (
    SELECT 1
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'users'
      AND column_name = 'thunderbet_id'
  ) THEN
    UPDATE public.users
    SET thunderbet_id = COALESCE(thunderbet_id, betnexa_id)
    WHERE thunderbet_id IS NULL
      AND betnexa_id IS NOT NULL;
    ALTER TABLE public.users DROP COLUMN betnexa_id;
  END IF;
END $$;

ALTER TABLE public.users
  ADD COLUMN IF NOT EXISTS thunderbet_id TEXT;

CREATE UNIQUE INDEX IF NOT EXISTS idx_users_thunderbet_id
  ON public.users (UPPER(thunderbet_id))
  WHERE thunderbet_id IS NOT NULL;

DROP INDEX IF EXISTS public.idx_users_betnexa_id;


-- ======================================================================
-- SOURCE: migrations\add_is_halftime.sql
-- ======================================================================
-- Add is_halftime column to games table
ALTER TABLE games ADD COLUMN IF NOT EXISTS is_halftime BOOLEAN DEFAULT FALSE;

-- Add updated_at trigger if not exists
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create trigger
DROP TRIGGER IF EXISTS update_games_updated_at ON games;
CREATE TRIGGER update_games_updated_at
BEFORE UPDATE ON games
FOR EACH ROW
EXECUTE FUNCTION update_updated_at_column();


-- ======================================================================
-- SOURCE: migrations\add_manually_edited_at_to_markets.sql
-- ======================================================================
-- Migration: Add manually_edited_at column to markets table
-- This tracks when an admin has manually edited market odds
-- to prevent live sync from overwriting admin edits

ALTER TABLE markets ADD COLUMN IF NOT EXISTS manually_edited_at TIMESTAMP NULL;

-- Add comment to document the purpose
COMMENT ON COLUMN markets.manually_edited_at IS 'Timestamp when admin manually edited this market odds. If recent, live sync will skip overwriting.';


-- ======================================================================
-- SOURCE: migrations\add_payment_type_to_transactions.sql
-- ======================================================================
-- Migration: Add payment_type metadata to transactions for Daraja flow
-- This column is used to preserve deposit/activation/priority payment intent for idempotent callback handling.

ALTER TABLE transactions
ADD COLUMN IF NOT EXISTS payment_type TEXT;

COMMENT ON COLUMN transactions.payment_type IS 'Daraja payment intent for user STK push payments: deposit, activation, or priority';


-- ======================================================================
-- SOURCE: migrations\add_user_presence.sql
-- ======================================================================
-- Create user_presence table for real-time activity tracking
CREATE TABLE IF NOT EXISTS user_presence (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  session_id TEXT UNIQUE NOT NULL,
  last_activity TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  login_time TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  status TEXT DEFAULT 'online' CHECK (status IN ('online', 'idle', 'offline')),
  user_agent TEXT,
  ip_address TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create indexes for better query performance
CREATE INDEX IF NOT EXISTS idx_user_presence_user_id ON user_presence(user_id);
CREATE INDEX IF NOT EXISTS idx_user_presence_last_activity ON user_presence(last_activity DESC);
CREATE INDEX IF NOT EXISTS idx_user_presence_status ON user_presence(status);
CREATE INDEX IF NOT EXISTS idx_user_presence_session_id ON user_presence(session_id);

-- Enable realtime for user_presence table
DO $$ BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE user_presence;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

-- Create function to automatically update updated_at
CREATE OR REPLACE FUNCTION update_user_presence_timestamp()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create trigger for updated_at
DROP TRIGGER IF EXISTS update_user_presence_timestamp_trigger ON user_presence;
CREATE TRIGGER update_user_presence_timestamp_trigger
BEFORE UPDATE ON user_presence
FOR EACH ROW
EXECUTE FUNCTION update_user_presence_timestamp();

-- Create function to cleanup stale sessions (older than 60 seconds)
CREATE OR REPLACE FUNCTION cleanup_stale_presence_sessions()
RETURNS void AS $$
BEGIN
  DELETE FROM user_presence
  WHERE last_activity < NOW() - INTERVAL '60 seconds';
END;
$$ LANGUAGE plpgsql;


-- ======================================================================
-- SOURCE: migrations\create_betslip_shares_table.sql
-- ======================================================================
-- Create betslip_shares table for storing shared betslip links
CREATE TABLE IF NOT EXISTS betslip_shares (
  id BIGSERIAL PRIMARY KEY,
  code VARCHAR(10) UNIQUE NOT NULL,
  selections JSONB NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  expires_at TIMESTAMPTZ NOT NULL,
  accessed_count INT DEFAULT 0,
  last_accessed_at TIMESTAMPTZ
);

-- Create index on code for faster lookups
CREATE INDEX IF NOT EXISTS idx_betslip_shares_code ON betslip_shares(code);

-- Create index on expires_at to help with cleanup of expired records
CREATE INDEX IF NOT EXISTS idx_betslip_shares_expires_at ON betslip_shares(expires_at);

-- Optional: Add a policy for Row Level Security (if using Supabase RLS)
-- This allows anyone to read betslip shares (they're meant to be public links)
ALTER TABLE betslip_shares ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Allow public access to betslip shares" ON betslip_shares;
CREATE POLICY "Allow public access to betslip shares" ON betslip_shares
  FOR SELECT
  USING (true);

-- Optional: Create a function to clean up expired betslip shares
CREATE OR REPLACE FUNCTION cleanup_expired_betslip_shares()
RETURNS void AS $$
BEGIN
  DELETE FROM betslip_shares
  WHERE expires_at < NOW();
END;
$$ LANGUAGE plpgsql;

-- You can schedule this function to run periodically using a cron job in Supabase
-- SELECT cron.schedule('cleanup_expired_betslip_shares', '0 2 * * *', 'SELECT cleanup_expired_betslip_shares()');


-- ======================================================================
-- SOURCE: migrations\create_c2b_mismatches_table.sql
-- ======================================================================
CREATE TABLE IF NOT EXISTS public.c2b_mismatches (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  transaction_id TEXT NOT NULL UNIQUE,
  mpesa_receipt TEXT UNIQUE,
  account_reference TEXT,
  phone_number TEXT,
  amount NUMERIC(15, 2) NOT NULL CHECK (amount > 0),
  payer_name TEXT,
  transaction_type TEXT,
  business_short_code TEXT,
  transaction_time TEXT,
  raw_payload JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_c2b_mismatches_created_at
  ON public.c2b_mismatches (created_at DESC);

CREATE INDEX IF NOT EXISTS idx_c2b_mismatches_account_reference
  ON public.c2b_mismatches (account_reference);

ALTER TABLE public.c2b_mismatches ENABLE ROW LEVEL SECURITY;

GRANT ALL ON public.c2b_mismatches TO service_role;


-- ======================================================================
-- SOURCE: migrations\create_deposits_and_activation_fees.sql
-- ======================================================================
-- =============================================
-- Migration: Create deposits and activation_fees tables
-- Run this in Supabase SQL Editor
-- =============================================

-- 1. DEPOSITS TABLE — stores only regular M-Pesa deposits (NOT activation/priority fees)
CREATE TABLE IF NOT EXISTS deposits (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id TEXT NOT NULL,
  amount NUMERIC(12,2) NOT NULL,
  phone_number TEXT,
  external_reference TEXT,
  checkout_request_id TEXT,
  mpesa_receipt TEXT,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'completed', 'failed', 'cancelled')),
  method TEXT DEFAULT 'M-Pesa STK Push',
  description TEXT,
  admin_notes TEXT,
  completed_at TIMESTAMPTZ,
  completed_by TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Indexes for deposits
CREATE INDEX IF NOT EXISTS idx_deposits_user_id ON deposits(user_id);
CREATE INDEX IF NOT EXISTS idx_deposits_status ON deposits(status);
CREATE INDEX IF NOT EXISTS idx_deposits_external_reference ON deposits(external_reference);
CREATE INDEX IF NOT EXISTS idx_deposits_created_at ON deposits(created_at DESC);

-- 2. ACTIVATION_FEES TABLE — stores KSH 1000 activation fees and KSH 399 priority fees
CREATE TABLE IF NOT EXISTS activation_fees (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id TEXT NOT NULL,
  fee_type TEXT NOT NULL CHECK (fee_type IN ('activation', 'priority')),
  amount NUMERIC(12,2) NOT NULL,
  phone_number TEXT,
  external_reference TEXT,
  checkout_request_id TEXT,
  mpesa_receipt TEXT,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'completed', 'failed', 'cancelled')),
  related_withdrawal_id TEXT,  -- For priority fees: links to the withdrawal being prioritized
  method TEXT DEFAULT 'M-Pesa STK Push',
  description TEXT,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Indexes for activation_fees
CREATE INDEX IF NOT EXISTS idx_activation_fees_user_id ON activation_fees(user_id);
CREATE INDEX IF NOT EXISTS idx_activation_fees_fee_type ON activation_fees(fee_type);
CREATE INDEX IF NOT EXISTS idx_activation_fees_status ON activation_fees(status);
CREATE INDEX IF NOT EXISTS idx_activation_fees_external_reference ON activation_fees(external_reference);
CREATE INDEX IF NOT EXISTS idx_activation_fees_created_at ON activation_fees(created_at DESC);

-- 3. RLS Policies (disable RLS since we use service key)
ALTER TABLE deposits ENABLE ROW LEVEL SECURITY;
ALTER TABLE activation_fees ENABLE ROW LEVEL SECURITY;

-- Allow service role full access
DROP POLICY IF EXISTS "Service role full access on deposits" ON deposits;
CREATE POLICY "Service role full access on deposits" ON deposits
  FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Service role full access on activation_fees" ON activation_fees;
CREATE POLICY "Service role full access on activation_fees" ON activation_fees
  FOR ALL USING (true) WITH CHECK (true);

-- Allow authenticated users to read their own records
DROP POLICY IF EXISTS "Users can view own deposits" ON deposits;
CREATE POLICY "Users can view own deposits" ON deposits
  FOR SELECT USING (auth.uid()::text = user_id);

DROP POLICY IF EXISTS "Users can view own activation_fees" ON activation_fees;
CREATE POLICY "Users can view own activation_fees" ON activation_fees
  FOR SELECT USING (auth.uid()::text = user_id);


-- ======================================================================
-- SOURCE: migrations\create_match_events_table.sql
-- ======================================================================
-- Create match_events table for automated event scheduling
CREATE TABLE IF NOT EXISTS match_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  game_id UUID NOT NULL REFERENCES games(id) ON DELETE CASCADE,
  event_type TEXT NOT NULL, -- 'kickoff' | 'halftime' | 'resume' | 'score_update' | 'end'
  scheduled_at TIMESTAMP NOT NULL, -- When this event should trigger (UTC ISO)
  executed_at TIMESTAMP NULL, -- When event actually executed
  execution_started_at TIMESTAMPTZ NULL, -- Lease to prevent duplicate execution across workers
  event_data JSONB, -- Event-specific data (e.g., {"homeScore": 1, "awayScore": 0} for score updates)
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW(),
  UNIQUE(game_id, event_type, scheduled_at)
);

-- Also upgrade installations where this table was created by the original migration.
ALTER TABLE match_events
  ADD COLUMN IF NOT EXISTS execution_started_at TIMESTAMPTZ NULL;

-- Create indexes for efficient queries
CREATE INDEX IF NOT EXISTS idx_match_events_game_id ON match_events(game_id);
CREATE INDEX IF NOT EXISTS idx_match_events_scheduled_at ON match_events(scheduled_at);
CREATE INDEX IF NOT EXISTS idx_match_events_executed_at ON match_events(executed_at);
CREATE INDEX IF NOT EXISTS idx_match_events_is_active_pending ON match_events(is_active, executed_at) WHERE executed_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_match_events_execution_started_at
  ON match_events(execution_started_at)
  WHERE executed_at IS NULL AND is_active = true;

-- Note: RLS is managed at the backend via checkAdmin middleware
-- The backend validates admin status and only processes requests from authenticated admin users


-- ======================================================================
-- SOURCE: migrations\create_scheduled_bet_sms_table.sql
-- ======================================================================
CREATE TABLE IF NOT EXISTS public.scheduled_bet_sms (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  bet_id TEXT NOT NULL,
  scheduled_at TIMESTAMPTZ NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'processing', 'sent', 'failed', 'cancelled')),
  execution_started_at TIMESTAMPTZ,
  executed_at TIMESTAMPTZ,
  sms_sent BOOLEAN,
  error_message TEXT,
  created_by TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_scheduled_bet_sms_active_bet
  ON public.scheduled_bet_sms (bet_id)
  WHERE status IN ('pending', 'processing');

CREATE INDEX IF NOT EXISTS idx_scheduled_bet_sms_due
  ON public.scheduled_bet_sms (scheduled_at)
  WHERE status = 'pending';

ALTER TABLE public.scheduled_bet_sms ENABLE ROW LEVEL SECURITY;
GRANT ALL ON public.scheduled_bet_sms TO service_role;


-- ======================================================================
-- SOURCE: migrations\create_sms_history_table.sql
-- ======================================================================
CREATE TABLE IF NOT EXISTS public.sms_history (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  provider TEXT NOT NULL DEFAULT 'TextSMS',
  recipient TEXT NOT NULL,
  normalized_recipient TEXT,
  shortcode TEXT,
  message TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'sent', 'failed')),
  provider_message_id TEXT,
  response_code TEXT,
  response_description TEXT,
  error_message TEXT,
  provider_response JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_sms_history_created_at
  ON public.sms_history (created_at DESC);

CREATE INDEX IF NOT EXISTS idx_sms_history_status_created_at
  ON public.sms_history (status, created_at DESC);

ALTER TABLE public.sms_history ENABLE ROW LEVEL SECURITY;
GRANT ALL ON public.sms_history TO service_role;


-- ======================================================================
-- SOURCE: migrations\add_fund_transfers_table.sql
-- ======================================================================
-- Migration: Add dedicated fund_transfers table for deposits and withdrawals
-- This table will track all deposit and withdrawal transactions
-- It complements the existing transactions table with more specific fields for fund transfer tracking

-- Create fund transfer status enum if not exists
DO $$ BEGIN
  CREATE TYPE fund_transfer_status AS ENUM ('pending', 'processing', 'completed', 'failed', 'cancelled');
EXCEPTION WHEN duplicate_object THEN null;
END $$;

-- Create fund transfer type enum if not exists
DO $$ BEGIN
  CREATE TYPE fund_transfer_type AS ENUM ('deposit', 'withdrawal');
EXCEPTION WHEN duplicate_object THEN null;
END $$;

-- ==================== FUND TRANSFERS TABLE ====================
CREATE TABLE IF NOT EXISTS fund_transfers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  transaction_id UUID REFERENCES transactions(id) ON DELETE SET NULL,
  payment_id UUID REFERENCES payments(id) ON DELETE SET NULL,
  transfer_type fund_transfer_type NOT NULL,
  amount DECIMAL(15,2) NOT NULL,
  phone_number TEXT NOT NULL,
  status fund_transfer_status DEFAULT 'pending',
  method TEXT DEFAULT 'M-Pesa',

  -- Payment Reference
  external_reference TEXT UNIQUE,
  checkout_request_id TEXT,
  mpesa_receipt TEXT,
  result_code TEXT,
  result_description TEXT,

  -- For deposits
  is_stk_push_sent BOOLEAN DEFAULT FALSE,
  stk_sent_at TIMESTAMP NULL,

  -- For withdrawals
  withdrawal_destination TEXT,
  withdrawal_fee DECIMAL(15,2) DEFAULT 0.00,

  -- Admin notes and tracking
  admin_notes TEXT,
  completed_by UUID REFERENCES users(id) ON DELETE SET NULL,
  completed_at TIMESTAMP NULL,
  failed_at TIMESTAMP NULL,
  cancelled_at TIMESTAMP NULL,

  -- Timestamps
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW(),

  -- Indexes for quick lookups
  CONSTRAINT check_valid_amount CHECK (amount > 0)
);

-- ==================== INDEXES ====================
CREATE INDEX IF NOT EXISTS idx_fund_transfers_user_id ON fund_transfers(user_id);
CREATE INDEX IF NOT EXISTS idx_fund_transfers_status ON fund_transfers(status);
CREATE INDEX IF NOT EXISTS idx_fund_transfers_type ON fund_transfers(transfer_type);
CREATE INDEX IF NOT EXISTS idx_fund_transfers_user_type ON fund_transfers(user_id, transfer_type);
CREATE INDEX IF NOT EXISTS idx_fund_transfers_user_status ON fund_transfers(user_id, status);
CREATE INDEX IF NOT EXISTS idx_fund_transfers_created_at ON fund_transfers(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_fund_transfers_external_ref ON fund_transfers(external_reference);
CREATE INDEX IF NOT EXISTS idx_fund_transfers_mpesa_receipt ON fund_transfers(mpesa_receipt);

-- ==================== FUNCTION: Auto-sync fund_transfers to transactions ====================
CREATE OR REPLACE FUNCTION sync_fund_transfer_to_transaction()
RETURNS TRIGGER AS $$
BEGIN
  -- When a fund_transfer is created or updated, ensure corresponding transaction exists
  IF NEW.id IS NOT NULL THEN
    -- Check if transaction already linked
    IF NEW.transaction_id IS NULL THEN
      -- Update fund_transfer with transaction_id if a matching transaction exists
      UPDATE fund_transfers
      SET transaction_id = t.id,
          updated_at = NOW()
      FROM transactions t
      WHERE t.user_id = NEW.user_id
        AND t.amount = NEW.amount
        AND t.type = CASE
          WHEN NEW.transfer_type = 'deposit' THEN 'deposit'
          WHEN NEW.transfer_type = 'withdrawal' THEN 'withdrawal'
        END
        AND t.status = CASE
          WHEN NEW.status = 'pending' THEN 'pending'
          WHEN NEW.status = 'completed' THEN 'completed'
          WHEN NEW.status = 'failed' THEN 'failed'
          WHEN NEW.status = 'cancelled' THEN 'cancelled'
          WHEN NEW.status IN ('processing') THEN 'pending'
        END
        AND fund_transfers.id = NEW.id
        AND fund_transfers.transaction_id IS NULL;
    END IF;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS fund_transfer_sync_trigger ON fund_transfers;
CREATE TRIGGER fund_transfer_sync_trigger
AFTER INSERT OR UPDATE ON fund_transfers
FOR EACH ROW
EXECUTE FUNCTION sync_fund_transfer_to_transaction();

-- ==================== FUNCTION: Update fund_transfers when transactions change ====================
CREATE OR REPLACE FUNCTION update_fund_transfer_on_transaction_change()
RETURNS TRIGGER AS $$
BEGIN
  -- When a transaction status changes, update the corresponding fund_transfer
  IF NEW.type IN ('deposit', 'withdrawal') AND NEW.transaction_id IS NOT NULL THEN
    UPDATE fund_transfers
    SET status = CASE
          WHEN NEW.status = 'pending' THEN 'pending'
          WHEN NEW.status = 'completed' THEN 'completed'
          WHEN NEW.status = 'failed' THEN 'failed'
          WHEN NEW.status = 'cancelled' THEN 'cancelled'
        END,
        updated_at = NOW(),
        completed_at = CASE WHEN NEW.status = 'completed' THEN NOW() ELSE completed_at END,
        failed_at = CASE WHEN NEW.status = 'failed' THEN NOW() ELSE failed_at END
    WHERE transaction_id = NEW.id;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Note: This trigger will be created in the main schema if transactions table exists
-- Uncomment below if applying this after transactions table is created:
-- CREATE TRIGGER transaction_update_fund_transfer_trigger
-- AFTER UPDATE ON transactions
-- FOR EACH ROW
-- EXECUTE FUNCTION update_fund_transfer_on_transaction_change();

-- ==================== ROW LEVEL SECURITY ====================
-- Enable RLS on fund_transfers table
ALTER TABLE fund_transfers ENABLE ROW LEVEL SECURITY;

-- Policy 1: Allow authenticated users to INSERT their own fund transfers
DROP POLICY IF EXISTS "allow_insert_own_fund_transfers" ON fund_transfers;
CREATE POLICY "allow_insert_own_fund_transfers" ON fund_transfers
  FOR INSERT
  WITH CHECK (auth.uid() = user_id);

-- Policy 2: Allow authenticated users to SELECT their own fund transfers
DROP POLICY IF EXISTS "allow_select_own_fund_transfers" ON fund_transfers;
CREATE POLICY "allow_select_own_fund_transfers" ON fund_transfers
  FOR SELECT
  USING (auth.uid() = user_id);

-- Policy 3: Allow authenticated users to UPDATE their own fund transfers
DROP POLICY IF EXISTS "allow_update_own_fund_transfers" ON fund_transfers;
CREATE POLICY "allow_update_own_fund_transfers" ON fund_transfers
  FOR UPDATE
  USING (auth.uid() = user_id);

-- Policy 4: Allow service role (backend) full access (for admin operations and callbacks)
DROP POLICY IF EXISTS "allow_service_role_all_operations" ON fund_transfers;
CREATE POLICY "allow_service_role_all_operations" ON fund_transfers
  FOR ALL
  USING (true)
  WITH CHECK (true);

-- ==================== GRANTS ====================
GRANT SELECT, INSERT, UPDATE, DELETE ON fund_transfers TO authenticated;
GRANT SELECT ON fund_transfers TO anon;
GRANT ALL ON fund_transfers TO service_role;

-- ==================== COMMENTS ====================
COMMENT ON TABLE fund_transfers IS 'Dedicated table for tracking all deposit and withdrawal transactions, linked to transactions and payments tables';
COMMENT ON COLUMN fund_transfers.transfer_type IS 'Type of fund transfer: deposit (user funding account) or withdrawal (user withdrawing funds)';
COMMENT ON COLUMN fund_transfers.status IS 'Current status of the fund transfer (pending, processing, completed, failed, cancelled)';
COMMENT ON COLUMN fund_transfers.external_reference IS 'PayHero or external payment provider reference ID';
COMMENT ON COLUMN fund_transfers.mpesa_receipt IS 'M-Pesa transaction receipt for completed payments';
COMMENT ON COLUMN fund_transfers.withdrawal_destination IS 'M-Pesa phone number or account for withdrawal';


-- ======================================================================
-- SOURCE: migrations\ensure_deposit_columns.sql
-- ======================================================================
-- Run this in Supabase SQL Editor to ensure all deposit-related columns exist
-- This is safe to run multiple times

-- Add missing columns to transactions table
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS checkout_request_id TEXT;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS mpesa_receipt TEXT;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS description TEXT;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS admin_notes TEXT;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS method TEXT DEFAULT 'M-Pesa STK Push';
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS phone_number TEXT;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS balance_before DECIMAL(15,2);
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS balance_after DECIMAL(15,2);
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS completed_by UUID;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS completed_at TIMESTAMP;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS failed_at TIMESTAMP;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT NOW();

-- Ensure payments table exists for STK push tracking
CREATE TABLE IF NOT EXISTS payments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL,
  amount DECIMAL(15,2) NOT NULL,
  phone_number TEXT,
  external_reference TEXT UNIQUE,
  checkout_request_id TEXT UNIQUE,
  status TEXT DEFAULT 'PENDING',
  mpesa_receipt_number TEXT,
  result_code TEXT,
  result_desc TEXT,
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW()
);

-- Ensure RLS is disabled for service key access (server uses service key)
ALTER TABLE transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE payments ENABLE ROW LEVEL SECURITY;

-- Allow service role full access
DROP POLICY IF EXISTS "Service role full access to transactions" ON transactions;
CREATE POLICY "Service role full access to transactions" ON transactions
  FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Service role full access to payments" ON payments;
CREATE POLICY "Service role full access to payments" ON payments
  FOR ALL USING (true) WITH CHECK (true);

-- Grant permissions
GRANT ALL ON transactions TO authenticated;
GRANT ALL ON transactions TO service_role;
GRANT ALL ON payments TO authenticated;
GRANT ALL ON payments TO service_role;

-- Verify: show current columns
SELECT column_name, data_type FROM information_schema.columns
WHERE table_name = 'transactions' ORDER BY ordinal_position;


-- ======================================================================
-- SOURCE: migrations\fix_all_tables.sql
-- ======================================================================
-- ============================================================
-- COMPLETE FIX: Ensure transactions and fund_transfers tables
-- match ALL backend insert operations exactly
-- Run this in Supabase SQL Editor
-- ============================================================

-- ==================== 1. ENUM TYPES ====================
-- Ensure all required enum types exist

DO $$ BEGIN
  CREATE TYPE transaction_status AS ENUM ('pending', 'completed', 'failed', 'cancelled');
EXCEPTION WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
  CREATE TYPE transaction_type AS ENUM ('deposit', 'withdrawal', 'bet_placement', 'bet_payout', 'admin_adjustment');
EXCEPTION WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
  CREATE TYPE fund_transfer_status AS ENUM ('pending', 'processing', 'completed', 'failed', 'cancelled');
EXCEPTION WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
  CREATE TYPE fund_transfer_type AS ENUM ('deposit', 'withdrawal');
EXCEPTION WHEN duplicate_object THEN null;
END $$;


-- ==================== 2. TRANSACTIONS TABLE ====================
-- Create if not exists
CREATE TABLE IF NOT EXISTS transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  transaction_id TEXT UNIQUE,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  bet_id UUID REFERENCES bets(id) ON DELETE SET NULL,
  type transaction_type NOT NULL,
  amount DECIMAL(15,2) NOT NULL,
  balance_before DECIMAL(15,2),
  balance_after DECIMAL(15,2),
  status transaction_status DEFAULT 'pending',
  method TEXT DEFAULT 'M-Pesa STK Push',
  phone_number TEXT,
  external_reference TEXT,
  checkout_request_id TEXT,
  mpesa_receipt TEXT,
  description TEXT,
  admin_notes TEXT,
  completed_by UUID REFERENCES users(id) ON DELETE SET NULL,
  created_at TIMESTAMP DEFAULT NOW(),
  completed_at TIMESTAMP NULL,
  failed_at TIMESTAMP NULL,
  updated_at TIMESTAMP DEFAULT NOW()
);

-- Add any missing columns (safe - does nothing if they already exist)
DO $$ BEGIN
  ALTER TABLE transactions ADD COLUMN IF NOT EXISTS balance_before DECIMAL(15,2);
EXCEPTION WHEN others THEN null;
END $$;

DO $$ BEGIN
  ALTER TABLE transactions ADD COLUMN IF NOT EXISTS balance_after DECIMAL(15,2);
EXCEPTION WHEN others THEN null;
END $$;

DO $$ BEGIN
  ALTER TABLE transactions ADD COLUMN IF NOT EXISTS method TEXT DEFAULT 'M-Pesa STK Push';
EXCEPTION WHEN others THEN null;
END $$;

DO $$ BEGIN
  ALTER TABLE transactions ADD COLUMN IF NOT EXISTS phone_number TEXT;
EXCEPTION WHEN others THEN null;
END $$;

DO $$ BEGIN
  ALTER TABLE transactions ADD COLUMN IF NOT EXISTS checkout_request_id TEXT;
EXCEPTION WHEN others THEN null;
END $$;

DO $$ BEGIN
  ALTER TABLE transactions ADD COLUMN IF NOT EXISTS mpesa_receipt TEXT;
EXCEPTION WHEN others THEN null;
END $$;

DO $$ BEGIN
  ALTER TABLE transactions ADD COLUMN IF NOT EXISTS description TEXT;
EXCEPTION WHEN others THEN null;
END $$;

DO $$ BEGIN
  ALTER TABLE transactions ADD COLUMN IF NOT EXISTS admin_notes TEXT;
EXCEPTION WHEN others THEN null;
END $$;

DO $$ BEGIN
  ALTER TABLE transactions ADD COLUMN IF NOT EXISTS completed_by UUID REFERENCES users(id) ON DELETE SET NULL;
EXCEPTION WHEN others THEN null;
END $$;

DO $$ BEGIN
  ALTER TABLE transactions ADD COLUMN IF NOT EXISTS completed_at TIMESTAMP NULL;
EXCEPTION WHEN others THEN null;
END $$;

DO $$ BEGIN
  ALTER TABLE transactions ADD COLUMN IF NOT EXISTS failed_at TIMESTAMP NULL;
EXCEPTION WHEN others THEN null;
END $$;

DO $$ BEGIN
  ALTER TABLE transactions ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT NOW();
EXCEPTION WHEN others THEN null;
END $$;

-- Create indexes on transactions
CREATE INDEX IF NOT EXISTS idx_transactions_user_id ON transactions(user_id);
CREATE INDEX IF NOT EXISTS idx_transactions_type ON transactions(type);
CREATE INDEX IF NOT EXISTS idx_transactions_status ON transactions(status);
CREATE INDEX IF NOT EXISTS idx_transactions_created_at ON transactions(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_external_ref ON transactions(external_reference);


-- ==================== 3. FUND TRANSFERS TABLE ====================
CREATE TABLE IF NOT EXISTS fund_transfers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  transaction_id UUID REFERENCES transactions(id) ON DELETE SET NULL,
  payment_id UUID REFERENCES payments(id) ON DELETE SET NULL,
  transfer_type fund_transfer_type NOT NULL,
  amount DECIMAL(15,2) NOT NULL,
  phone_number TEXT NOT NULL,
  status fund_transfer_status DEFAULT 'pending',
  method TEXT DEFAULT 'M-Pesa',
  external_reference TEXT UNIQUE,
  checkout_request_id TEXT,
  mpesa_receipt TEXT,
  result_code TEXT,
  result_description TEXT,
  is_stk_push_sent BOOLEAN DEFAULT FALSE,
  stk_sent_at TIMESTAMP NULL,
  withdrawal_destination TEXT,
  withdrawal_fee DECIMAL(15,2) DEFAULT 0.00,
  admin_notes TEXT,
  completed_by UUID REFERENCES users(id) ON DELETE SET NULL,
  completed_at TIMESTAMP NULL,
  failed_at TIMESTAMP NULL,
  cancelled_at TIMESTAMP NULL,
  created_at TIMESTAMP DEFAULT NOW(),
  updated_at TIMESTAMP DEFAULT NOW(),
  CONSTRAINT check_valid_amount CHECK (amount > 0)
);

-- Create indexes on fund_transfers
CREATE INDEX IF NOT EXISTS idx_fund_transfers_user_id ON fund_transfers(user_id);
CREATE INDEX IF NOT EXISTS idx_fund_transfers_status ON fund_transfers(status);
CREATE INDEX IF NOT EXISTS idx_fund_transfers_type ON fund_transfers(transfer_type);
CREATE INDEX IF NOT EXISTS idx_fund_transfers_user_type ON fund_transfers(user_id, transfer_type);
CREATE INDEX IF NOT EXISTS idx_fund_transfers_user_status ON fund_transfers(user_id, status);
CREATE INDEX IF NOT EXISTS idx_fund_transfers_created_at ON fund_transfers(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_fund_transfers_external_ref ON fund_transfers(external_reference);
CREATE INDEX IF NOT EXISTS idx_fund_transfers_mpesa_receipt ON fund_transfers(mpesa_receipt);


-- ==================== 4. ROW LEVEL SECURITY ====================

-- Transactions RLS
ALTER TABLE transactions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "allow_service_role_all_transactions" ON transactions;
CREATE POLICY "allow_service_role_all_transactions" ON transactions
  FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "allow_select_own_transactions" ON transactions;
CREATE POLICY "allow_select_own_transactions" ON transactions
  FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "allow_insert_own_transactions" ON transactions;
CREATE POLICY "allow_insert_own_transactions" ON transactions
  FOR INSERT WITH CHECK (auth.uid() = user_id);

-- Fund Transfers RLS
ALTER TABLE fund_transfers ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "allow_service_role_all_fund_transfers" ON fund_transfers;
CREATE POLICY "allow_service_role_all_fund_transfers" ON fund_transfers
  FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "allow_select_own_fund_transfers" ON fund_transfers;
CREATE POLICY "allow_select_own_fund_transfers" ON fund_transfers
  FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "allow_insert_own_fund_transfers" ON fund_transfers;
CREATE POLICY "allow_insert_own_fund_transfers" ON fund_transfers
  FOR INSERT WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "allow_update_own_fund_transfers" ON fund_transfers;
CREATE POLICY "allow_update_own_fund_transfers" ON fund_transfers
  FOR UPDATE USING (auth.uid() = user_id);


-- ==================== 5. GRANTS ====================

GRANT SELECT, INSERT, UPDATE, DELETE ON transactions TO authenticated;
GRANT SELECT ON transactions TO anon;
GRANT ALL ON transactions TO service_role;

GRANT SELECT, INSERT, UPDATE, DELETE ON fund_transfers TO authenticated;
GRANT SELECT ON fund_transfers TO anon;
GRANT ALL ON fund_transfers TO service_role;


-- ==================== 6. USERS TABLE - Ensure withdrawal columns exist ====================

DO $$ BEGIN
  ALTER TABLE users ADD COLUMN IF NOT EXISTS withdrawal_activated BOOLEAN DEFAULT FALSE;
EXCEPTION WHEN others THEN null;
END $$;

DO $$ BEGIN
  ALTER TABLE users ADD COLUMN IF NOT EXISTS withdrawal_activation_date TIMESTAMP NULL;
EXCEPTION WHEN others THEN null;
END $$;


-- ==================== DONE ====================
-- After running this, your backend inserts will work correctly.
-- All columns match the backend code exactly.


-- ======================================================================
-- SOURCE: migrations\fix_markets_upsert_constraint.sql
-- ======================================================================
-- Migration: Ensure unique constraint on markets table for UPSERT
-- This enables proper upsert functionality when updating specific market odds
-- while preserving other markets for the same game

-- Add unique constraint on (game_id, market_key) if it doesn't exist
-- First, check if constraint exists and create if needed
DO $$
BEGIN
  -- Try to add the unique constraint
  ALTER TABLE markets
  ADD CONSTRAINT unique_game_market_key UNIQUE (game_id, market_key);
EXCEPTION WHEN duplicate_object THEN
  -- Constraint already exists, that's fine
  NULL;
WHEN OTHERS THEN
  -- If there's another error, log it but continue
  RAISE NOTICE 'Note: Could not add unique constraint (may already exist): %', SQLERRM;
END $$;

-- Add comment to document the constraint
COMMENT ON CONSTRAINT unique_game_market_key ON markets
IS 'Ensures each game has one unique entry per market type. Used for UPSERT operations to update specific markets without losing others.';

-- Verify the markets table structure has what we need
ALTER TABLE markets ADD COLUMN IF NOT EXISTS manually_edited_at TIMESTAMP NULL;
COMMENT ON COLUMN markets.manually_edited_at IS 'Timestamp when admin manually edited this market odds. If recent, live sync will skip overwriting.';


-- ======================================================================
-- SOURCE: migrations\prioritize_admin_added_games.sql
-- ======================================================================
ALTER TABLE public.games
  ADD COLUMN IF NOT EXISTS is_admin_added BOOLEAN NOT NULL DEFAULT FALSE;

UPDATE public.games AS game
SET is_admin_added = TRUE
WHERE game.game_id ~ '^g[0-9]+$'
   OR EXISTS (
     SELECT 1
     FROM public.admin_logs AS admin_log
     WHERE admin_log.action = 'create_game'
       AND admin_log.target_type = 'game'
       AND admin_log.target_id::text = game.id::text
   );

CREATE INDEX IF NOT EXISTS idx_games_status_admin_added_id
  ON public.games (status, is_admin_added DESC, id ASC);


-- ======================================================================
-- SOURCE: migrations\resolve_c2b_mismatches.sql
-- ======================================================================
ALTER TABLE public.c2b_mismatches
  ADD COLUMN IF NOT EXISTS resolved_user_id UUID,
  ADD COLUMN IF NOT EXISTS resolved_user_phone TEXT,
  ADD COLUMN IF NOT EXISTS resolved_by UUID,
  ADD COLUMN IF NOT EXISTS resolved_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS resolution_transaction_id TEXT;

CREATE OR REPLACE FUNCTION public.resolve_c2b_mismatch(
  p_mismatch_id UUID,
  p_user_id UUID,
  p_admin_id UUID DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_mismatch public.c2b_mismatches%ROWTYPE;
  v_user RECORD;
  v_existing RECORD;
  v_external_reference TEXT;
  v_phone_number TEXT;
  v_balance_before NUMERIC(15, 2);
  v_balance_after NUMERIC(15, 2);
  v_stakeable_before NUMERIC(15, 2);
  v_now TIMESTAMPTZ := NOW();
  v_description TEXT;
BEGIN
  SELECT *
  INTO v_mismatch
  FROM public.c2b_mismatches
  WHERE id = p_mismatch_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'C2B payment not found';
  END IF;

  IF v_mismatch.resolved_at IS NOT NULL THEN
    IF v_mismatch.resolved_user_id = p_user_id THEN
      SELECT id, username, phone_number, account_balance
      INTO v_user
      FROM public.users
      WHERE id = p_user_id;

      RETURN jsonb_build_object(
        'already_resolved', TRUE,
        'credited', FALSE,
        'resolved_user_id', v_mismatch.resolved_user_id,
        'username', v_user.username,
        'phone_number', COALESCE(v_mismatch.resolved_user_phone, v_user.phone_number),
        'new_balance', v_user.account_balance
      );
    END IF;

    RAISE EXCEPTION 'C2B payment has already been resolved to another account'
      USING ERRCODE = '23505';
  END IF;

  IF v_mismatch.amount IS NULL OR v_mismatch.amount <= 0 THEN
    RAISE EXCEPTION 'C2B payment amount must be greater than zero';
  END IF;

  SELECT id, username, phone_number, account_balance, stakeable_balance
  INTO v_user
  FROM public.users
  WHERE id = p_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Selected user not found';
  END IF;

  IF COALESCE(v_user.phone_number, '') !~ '^\+?[0-9]{7,15}$' THEN
    RAISE EXCEPTION 'Selected user does not have a valid phone number for deposit SMS';
  END IF;

  v_external_reference := 'C2B-' || COALESCE(
    NULLIF(v_mismatch.mpesa_receipt, ''),
    v_mismatch.transaction_id
  );

  SELECT id, user_id, status
  INTO v_existing
  FROM public.transactions
  WHERE external_reference = v_external_reference
     OR (NULLIF(v_mismatch.mpesa_receipt, '') IS NOT NULL
         AND mpesa_receipt = v_mismatch.mpesa_receipt)
  LIMIT 1
  FOR UPDATE;

  IF FOUND THEN
    IF v_existing.status = 'completed' AND v_existing.user_id = p_user_id THEN
      UPDATE public.c2b_mismatches
      SET resolved_user_id = p_user_id,
          resolved_user_phone = v_user.phone_number,
          resolved_by = p_admin_id,
          resolved_at = v_now,
          resolution_transaction_id = v_external_reference
      WHERE id = p_mismatch_id;

      RETURN jsonb_build_object(
        'already_resolved', TRUE,
        'credited', FALSE,
        'resolved_user_id', p_user_id,
        'username', v_user.username,
        'phone_number', v_user.phone_number,
        'new_balance', v_user.account_balance
      );
    END IF;

    RAISE EXCEPTION 'This M-Pesa receipt already has a transaction record'
      USING ERRCODE = '23505';
  END IF;

  v_phone_number := CASE
    WHEN COALESCE(v_mismatch.phone_number, '') ~ '^\+?[0-9]{7,15}$'
      THEN v_mismatch.phone_number
    ELSE v_user.phone_number
  END;

  v_balance_before := COALESCE(v_user.account_balance, 0);
  v_stakeable_before := COALESCE(v_user.stakeable_balance, 0);
  v_balance_after := v_balance_before + v_mismatch.amount;
  v_description := format(
    'Manually resolved M-Pesa C2B Paybill payment (account: %s, payer: %s)',
    COALESCE(v_mismatch.account_reference, 'not provided'),
    COALESCE(v_mismatch.payer_name, 'not provided')
  );

  UPDATE public.users
  SET account_balance = v_balance_after,
      stakeable_balance = v_stakeable_before + v_mismatch.amount,
      updated_at = v_now
  WHERE id = p_user_id;

  INSERT INTO public.transactions (
    transaction_id,
    user_id,
    type,
    amount,
    balance_before,
    balance_after,
    status,
    method,
    phone_number,
    mpesa_receipt,
    external_reference,
    description,
    created_at,
    completed_at
  ) VALUES (
    v_external_reference,
    p_user_id,
    'deposit',
    v_mismatch.amount,
    v_balance_before,
    v_balance_after,
    'completed',
    'M-Pesa C2B Paybill',
    v_phone_number,
    NULLIF(v_mismatch.mpesa_receipt, ''),
    v_external_reference,
    v_description,
    v_now,
    v_now
  );

  INSERT INTO public.deposits (
    user_id,
    amount,
    phone_number,
    external_reference,
    mpesa_receipt,
    status,
    method,
    description,
    completed_at,
    created_at,
    updated_at
  ) VALUES (
    p_user_id::TEXT,
    v_mismatch.amount,
    v_phone_number,
    v_external_reference,
    NULLIF(v_mismatch.mpesa_receipt, ''),
    'completed',
    'M-Pesa C2B Paybill',
    v_description,
    v_now,
    v_now,
    v_now
  );

  UPDATE public.c2b_mismatches
  SET resolved_user_id = p_user_id,
      resolved_user_phone = v_user.phone_number,
      resolved_by = p_admin_id,
      resolved_at = v_now,
      resolution_transaction_id = v_external_reference
  WHERE id = p_mismatch_id;

  RETURN jsonb_build_object(
    'already_resolved', FALSE,
    'credited', TRUE,
    'resolved_user_id', p_user_id,
    'username', v_user.username,
    'phone_number', v_user.phone_number,
    'amount', v_mismatch.amount,
    'new_balance', v_balance_after,
    'transaction_id', v_external_reference
  );
END;
$$;

REVOKE ALL ON FUNCTION public.resolve_c2b_mismatch(UUID, UUID, UUID) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.resolve_c2b_mismatch(UUID, UUID, UUID) TO service_role;


-- ======================================================================
-- SOURCE: migrations\update_transactions_for_deposits.sql
-- ======================================================================
-- Update transactions table to support full deposit tracking
-- This migration adds missing columns and ensures transactions properly
-- store all deposit data for admin visibility

-- Add missing columns to transactions table if they don't exist
ALTER TABLE transactions
ADD COLUMN IF NOT EXISTS checkout_request_id TEXT,
ADD COLUMN IF NOT EXISTS admin_notes TEXT,
ADD COLUMN IF NOT EXISTS method TEXT DEFAULT 'M-Pesa STK Push',
ADD COLUMN IF NOT EXISTS completed_by UUID REFERENCES users(id) ON DELETE SET NULL;

-- Update the phone_number column to allow NULL (it comes later from callback)
ALTER TABLE transactions
ALTER COLUMN phone_number DROP NOT NULL;

-- Create index for efficient admin transaction queries
CREATE INDEX IF NOT EXISTS idx_transactions_user_id ON transactions(user_id);
CREATE INDEX IF NOT EXISTS idx_transactions_status ON transactions(status);
CREATE INDEX IF NOT EXISTS idx_transactions_type ON transactions(type);
CREATE INDEX IF NOT EXISTS idx_transactions_created_at ON transactions(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_external_reference ON transactions(external_reference);
CREATE INDEX IF NOT EXISTS idx_transactions_checkout_request_id ON transactions(checkout_request_id);

-- Create composite index for admin dashboard queries
CREATE INDEX IF NOT EXISTS idx_transactions_user_status_date ON transactions(user_id, status, created_at DESC);

-- Enable realtime for transactions table so admin sees updates live
DO $$ BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE transactions;
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

-- Add comment documenting the deposits workflow
COMMENT ON TABLE transactions IS 'Stores all user transactions including deposits, withdrawals, and bets.
For deposits: status starts as pending when STK push sent, updated when payment callback received or admin confirms.';

COMMENT ON COLUMN transactions.status IS 'pending (STK sent), completed (payment confirmed), failed (user cancelled/timeout), cancelled';
COMMENT ON COLUMN transactions.checkout_request_id IS 'PayHero checkout request ID for deposit tracking';
COMMENT ON COLUMN transactions.external_reference IS 'External payment reference for tracking across systems';
COMMENT ON COLUMN transactions.admin_notes IS 'Admin notes when marking deposits as completed';


-- ======================================================================
-- SOURCE: supabase_fix_rls.sql
-- ======================================================================
-- Fix RLS for fund_transfers table
-- This script ensures fund_transfers can be inserted from the backend

-- Step 1: Disable RLS on fund_transfers (service_role bypasses it anyway)
ALTER TABLE fund_transfers DISABLE ROW LEVEL SECURITY;

-- Step 2: Ensure fund_transfers table exists and grant permissions
GRANT ALL PRIVILEGES ON fund_transfers TO authenticated, anon, service_role;
GRANT USAGE ON SCHEMA public TO authenticated, anon, service_role;

-- Step 3: Make sure the enums are accessible
GRANT USAGE ON TYPE fund_transfer_type TO authenticated, anon, service_role;
GRANT USAGE ON TYPE fund_transfer_status TO authenticated, anon, service_role;

-- Step 4: Verify the table was created properly
-- Run this to check: SELECT * FROM information_schema.tables WHERE table_name = 'fund_transfers';

-- ======================================================================
-- COMPATIBILITY COLUMNS FROM ADMIN SQL SOURCES
-- ======================================================================
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS name TEXT;
ALTER TABLE public.users ADD COLUMN IF NOT EXISTS email_verified BOOLEAN DEFAULT FALSE;
UPDATE public.users SET email_verified = COALESCE(email_verified, is_verified, FALSE);

-- ======================================================================
-- EXTRA FEATURES FROM supabase-schema.sql
-- ======================================================================
CREATE OR REPLACE FUNCTION settle_bet(
  p_bet_id UUID,
  p_status bet_status,
  p_payout_amount DECIMAL DEFAULT 0
)
RETURNS VOID AS $$
DECLARE
  v_user_id UUID;
  v_stake DECIMAL;
BEGIN
  SELECT user_id, stake INTO v_user_id, v_stake FROM bets WHERE id = p_bet_id;
  UPDATE bets SET status = p_status, settled_at = NOW(), updated_at = NOW() WHERE id = p_bet_id;
  IF p_status = 'Won' THEN
    PERFORM update_user_balance(v_user_id, p_payout_amount, 'bet_payout');
    UPDATE users SET total_winnings = total_winnings + p_payout_amount WHERE id = v_user_id;
  ELSIF p_status = 'Lost' THEN
    PERFORM update_user_balance(v_user_id, 0, 'bet_lost');
  END IF;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION update_transaction_completion()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.status = 'completed' AND OLD.status != 'completed' THEN
    NEW.completed_at = NOW();
  ELSIF NEW.status = 'failed' AND OLD.status != 'failed' THEN
    NEW.failed_at = NOW();
  END IF;
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trigger_transactions_update ON transactions;
CREATE TRIGGER trigger_transactions_update
BEFORE UPDATE ON transactions
FOR EACH ROW
EXECUTE FUNCTION update_transaction_completion();

INSERT INTO settings (setting_key, setting_value, data_type, description) VALUES
('min_deposit','500','number','Minimum deposit amount in KSH'),
('min_stake','500','number','Minimum stake amount in KSH'),
('max_stake','1000000','number','Maximum stake amount in KSH'),
('withdrawal_fee_percentage','0','number','Withdrawal fee percentage'),
('deposit_fee_percentage','0','number','Deposit fee percentage')
ON CONFLICT (setting_key) DO NOTHING;

GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO service_role;

-- ======================================================================
-- MERGED ADMIN SEEDS FROM ALL ADMIN SQL SOURCES
-- ======================================================================
INSERT INTO public.users (
  username, name, phone_number, password, email, account_balance,
  total_bets, total_winnings, is_admin, is_verified, email_verified,
  verified_at, withdrawal_activated, role, status
) VALUES (
  'admin', 'Mulei Admin', '0714945142', '4306', 'admin@thunderbet.com',
  0, 0, 0, true, true, true, NOW(), false, 'admin', 'active'
)
ON CONFLICT (phone_number) DO UPDATE SET
  is_admin = true,
  role = 'admin',
  password = '4306',
  username = 'admin',
  name = 'Mulei Admin',
  email = 'admin@thunderbet.com',
  is_verified = true,
  email_verified = true,
  status = 'active',
  updated_at = NOW();

INSERT INTO public.users (
  username, name, phone_number, password, email, account_balance,
  total_bets, total_winnings, is_admin, is_verified, email_verified,
  verified_at, withdrawal_activated, role, status
) VALUES (
  'muleiadmin2', 'Mulei Admin 2', '0714945143', '4307',
  'muleiadmin2@thunderbet.com', 0, 0, 0, true, true, true,
  NOW(), false, 'admin', 'active'
)
ON CONFLICT (phone_number) DO UPDATE SET
  is_admin = true,
  role = 'admin',
  password = '4307',
  username = 'muleiadmin2',
  name = 'Mulei Admin 2',
  email = 'muleiadmin2@thunderbet.com',
  is_verified = true,
  email_verified = true,
  status = 'active',
  updated_at = NOW();

-- ======================================================================
-- SOURCE: add-game-northern-storm.sql
-- ======================================================================
-- ==================== ADD GAME: Northern Storm VS Rampage Fc ====================
-- League: Football
-- Kickoff: 11:00 PM on 23rd Feb 2026
-- Match Odds: 1 @2.80, X @3.58, 2 @3.63

DO $$
DECLARE
  v_game_id UUID;
BEGIN
  -- 1. Insert the main game
  INSERT INTO games (
    game_id,
    league,
    home_team,
    away_team,
    home_odds,
    draw_odds,
    away_odds,
    time,
    status,
    created_at,
    updated_at
  ) VALUES (
    'g' || to_char(NOW(), 'YYYYMMDDHHmmss') || '_northernstorm_rampage',
    'Football',
    'Northern Storm',
    'Rampage Fc',
    2.80,
    3.58,
    3.63,
    '2026-02-23T23:00:00Z',
    'upcoming',
    NOW(),
    NOW()
  ) RETURNING id INTO v_game_id;

  -- ==================== MATCH ODDS ====================
  INSERT INTO markets (game_id, market_type, market_key, odds) VALUES
  (v_game_id, 'match_odds', 'match_odds:1', 2.80),
  (v_game_id, 'match_odds', 'match_odds:X', 3.58),
  (v_game_id, 'match_odds', 'match_odds:2', 3.63),

  -- ==================== BTTS (Both Teams To Score) ====================
  (v_game_id, 'btts', 'btts:yes', 1.89),
  (v_game_id, 'btts', 'btts:no', 2.59),

  -- ==================== OVER/UNDER 1.5 GOALS ====================
  (v_game_id, 'over_under', 'over_under:over_1.5', 1.24),
  (v_game_id, 'over_under', 'over_under:under_1.5', 3.89),

  -- ==================== OVER/UNDER 2.5 GOALS ====================
  (v_game_id, 'over_under', 'over_under:over_2.5', 2.39),
  (v_game_id, 'over_under', 'over_under:under_2.5', 2.04),

  -- ==================== OVER/UNDER 3.5 GOALS ====================
  (v_game_id, 'over_under', 'over_under:over_3.5', 4.50),
  (v_game_id, 'over_under', 'over_under:under_3.5', 1.18),

  -- ==================== CORRECT SCORES ====================
  -- User-provided scores
  (v_game_id, 'correct_score', 'correct_score:3:1', 36.00),

  -- Generated common correct scores
  (v_game_id, 'correct_score', 'correct_score:0:0', 8.00),
  (v_game_id, 'correct_score', 'correct_score:1:0', 5.50),
  (v_game_id, 'correct_score', 'correct_score:0:1', 6.00),
  (v_game_id, 'correct_score', 'correct_score:2:0', 9.50),
  (v_game_id, 'correct_score', 'correct_score:0:2', 11.00),
  (v_game_id, 'correct_score', 'correct_score:1:1', 7.00),
  (v_game_id, 'correct_score', 'correct_score:2:1', 13.50),
  (v_game_id, 'correct_score', 'correct_score:1:2', 15.00),
  (v_game_id, 'correct_score', 'correct_score:3:0', 25.00),
  (v_game_id, 'correct_score', 'correct_score:0:3', 28.00),
  (v_game_id, 'correct_score', 'correct_score:2:2', 20.00),
  (v_game_id, 'correct_score', 'correct_score:3:2', 42.00),
  (v_game_id, 'correct_score', 'correct_score:2:3', 48.00),
  (v_game_id, 'correct_score', 'correct_score:4:0', 80.00),
  (v_game_id, 'correct_score', 'correct_score:0:4', 90.00),
  (v_game_id, 'correct_score', 'correct_score:4:1', 120.00),
  (v_game_id, 'correct_score', 'correct_score:1:4', 135.00),
  (v_game_id, 'correct_score', 'correct_score:3:3', 75.00),
  (v_game_id, 'correct_score', 'correct_score:4:2', 150.00),
  (v_game_id, 'correct_score', 'correct_score:2:4', 160.00),
  (v_game_id, 'correct_score', 'correct_score:5:0', 250.00),
  (v_game_id, 'correct_score', 'correct_score:0:5', 280.00),

  -- ==================== HALF TIME RESULT ====================
  (v_game_id, 'half_time_result', 'half_time_result:1', 2.10),
  (v_game_id, 'half_time_result', 'half_time_result:X', 3.40),
  (v_game_id, 'half_time_result', 'half_time_result:2', 3.20),

  -- ==================== DOUBLE CHANCE ====================
  (v_game_id, 'double_chance', 'double_chance:1X', 1.45),
  (v_game_id, 'double_chance', 'double_chance:12', 1.62),
  (v_game_id, 'double_chance', 'double_chance:X2', 1.82),

  -- ==================== GOAL MARKETS ====================
  (v_game_id, 'goals_home', 'goals_home:over_0.5', 1.15),
  (v_game_id, 'goals_home', 'goals_home:under_0.5', 5.50),
  (v_game_id, 'goals_away', 'goals_away:over_0.5', 1.28),
  (v_game_id, 'goals_away', 'goals_away:under_0.5', 4.00),
  (v_game_id, 'goals_home', 'goals_home:over_1.5', 2.75),
  (v_game_id, 'goals_home', 'goals_home:under_1.5', 1.45),
  (v_game_id, 'goals_away', 'goals_away:over_1.5', 3.10),
  (v_game_id, 'goals_away', 'goals_away:under_1.5', 1.35),

  -- ==================== FIRST GOAL SCORER ====================
  -- These would typically be added with player names when available
  (v_game_id, 'first_goal', 'first_goal:any_player', 1.35),
  (v_game_id, 'first_goal', 'first_goal:no_goal_ht', 1.55),

  -- ==================== LAST GOAL SCORER ====================
  (v_game_id, 'last_goal', 'last_goal:any_player', 1.40),
  (v_game_id, 'last_goal', 'last_goal:no_goal_match', 2.50),

  -- ==================== HANDICAP MARKETS ====================
  (v_game_id, 'handicap', 'handicap:home_-0.5', 1.95),
  (v_game_id, 'handicap', 'handicap:away_+0.5', 1.95),
  (v_game_id, 'handicap', 'handicap:home_-1.5', 3.50),
  (v_game_id, 'handicap', 'handicap:away_+1.5', 1.32),

  -- ==================== CORNER MARKETS ====================
  (v_game_id, 'corners', 'corners:over_7.5', 1.90),
  (v_game_id, 'corners', 'corners:under_7.5', 1.95),
  (v_game_id, 'corners', 'corners:over_9.5', 2.50),
  (v_game_id, 'corners', 'corners:under_9.5', 1.60),

  -- ==================== CARD MARKETS ====================
  (v_game_id, 'cards', 'cards:over_3.5', 1.80),
  (v_game_id, 'cards', 'cards:under_3.5', 2.05),
  (v_game_id, 'cards', 'cards:over_5.5', 2.40),
  (v_game_id, 'cards', 'cards:under_5.5', 1.65);

  -- Confirm insertion
  RAISE NOTICE 'Game inserted successfully with ID: %', v_game_id;
  RAISE NOTICE 'Added 60+ markets for Northern Storm VS Rampage Fc';
END $$;

-- ======================================================================
-- SOURCE EQUIVALENCE: supabase_migration.sql
-- The fund_transfers schema and grants from this legacy file are already
-- included above from migrations/add_fund_transfers_table.sql and
-- migrations/fix_all_tables.sql.
-- ======================================================================

-- ======================================================================
-- OPTIONAL MANUAL CLEANUP FROM MANUAL_CLEANUP_SQL.sql
-- Preserved but NOT executed. Remove comment markers only when explicitly needed.
-- ======================================================================
-- /*
-- MANUAL SQL CLEANUP for test deposits
-- Run this directly in Supabase SQL Editor for best results.
-- Replace the transaction IDs with your actual test transaction IDs.
-- */
--
-- -- Step 1: View test transactions to verify
-- SELECT id, external_reference, amount, mpesa_receipt, user_id, created_at
-- FROM transactions
-- WHERE external_reference LIKE '%ADMINTEST%'
--    OR external_reference LIKE '%TEST%'
--    OR mpesa_receipt IN ('SLF12345MJQ', 'QRR0TZ8JPF', 'ACT0000001');
--
-- -- Step 2: Delete test transactions (if above looks correct, run this)
-- DELETE FROM transactions
-- WHERE external_reference LIKE '%ADMINTEST%'
--    OR external_reference LIKE '%TEST%'
--    OR mpesa_receipt IN ('SLF12345MJQ', 'QRR0TZ8JPF', 'ACT0000001');
--
-- -- Step 3: Restore user balances - UPDATE based on your specific situation
-- -- Get current users with potentially incorrect balances
-- SELECT u.id, u.username, u.account_balance,
--        COALESCE(SUM(t.amount), 0) as total_real_deposits
-- FROM users u
-- LEFT JOIN transactions t ON u.id = t.user_id
--   AND t.type = 'deposit'
--   AND t.status = 'completed'
--   AND t.external_reference NOT LIKE '%ADMINTEST%'
--   AND t.external_reference NOT LIKE '%TEST%'
--   AND t.mpesa_receipt NOT IN ('SLF12345MJQ', 'QRR0TZ8JPF', 'ACT0000001')
-- GROUP BY u.id, u.username, u.account_balance;
--
-- -- Step 4: Update balances manually for affected users
-- -- Nelmkm: should be 10512 (remove KSH 16 from test)
-- UPDATE users SET account_balance = 10512 WHERE username = 'Nelmkm';
--
-- -- Paul: should be 0 (remove KSH 1234 from test)
-- UPDATE users SET account_balance = 0 WHERE username = 'Paul';
--
-- -- Buie: should be 1234 (remove KSH 2000 from test)
-- UPDATE users SET account_balance = 1234 WHERE username = 'Buie';
--
-- -- Step 5: Verify cleanup
-- SELECT * FROM transactions
-- WHERE external_reference LIKE '%ADMINTEST%'
--    OR external_reference LIKE '%TEST%'
--    OR mpesa_receipt IN ('SLF12345MJQ', 'QRR0TZ8JPF', 'ACT0000001');
--
-- -- If this query returns 0 rows, cleanup is complete!
--
COMMIT;
-- ======================================================================
-- END THUNDERBET COMPLETE DATABASE SETUP
-- ======================================================================
