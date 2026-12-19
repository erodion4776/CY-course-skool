import { createClient } from "@supabase/supabase-js";

// These are browser-safe Supabase project settings. A publishable key is
// designed for frontend use; never put a service-role/secret key here.
export const supabaseUrl = (import.meta.env.VITE_SUPABASE_URL as string | undefined)
  || "https://uhenwbdgzozxjvreivkw.supabase.co";
export const supabaseAnonKey = (import.meta.env.VITE_SUPABASE_ANON_KEY as string | undefined)
  || "sb_publishable_SZK8E9yVdAeZJUKthVDA9A_q8anwKST";

export const supabase = createClient(supabaseUrl, supabaseAnonKey, {
  auth: {
    persistSession: true,
    autoRefreshToken: true,
    detectSessionInUrl: true,
  },
});
