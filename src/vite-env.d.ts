/// <reference types="vite/client" />
interface ImportMetaEnv {
  readonly VITE_SUPABASE_URL: string;
  readonly VITE_SUPABASE_ANON_KEY: string;
  readonly VITE_API_URL?: string;
  readonly VITE_MIN_DEPOSIT_AMOUNT?: string;
  readonly VITE_ACTIVATION_FEE?: string;
  readonly VITE_PRIORITY_FEE?: string;
}

interface ImportMeta {
  readonly env: ImportMetaEnv;
}
