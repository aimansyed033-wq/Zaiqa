import type { Session } from '@supabase/supabase-js';
import { createContext, useContext, useEffect, useState } from 'react';
import { isRole, type Role } from './roles';
import { isConfigured, supabase } from './supabase';

type AuthState = { session: Session | null; role: Role | null; loading: boolean };

const AuthContext = createContext<AuthState>({ session: null, role: null, loading: true });

/** The account type saved in profiles.role (customer if the shop SQL has not been run yet). */
export async function fetchRole(userId: string): Promise<Role> {
  const { data, error } = await supabase.from('profiles').select('role').eq('id', userId).maybeSingle();
  if (error || !isRole(data?.role)) return 'customer';
  return data.role;
}

export function AuthProvider({ children }: { children: React.ReactNode }) {
  const [state, setState] = useState<AuthState>({ session: null, role: null, loading: isConfigured });

  useEffect(() => {
    if (!isConfigured) return;
    let alive = true;
    const apply = async (session: Session | null) => {
      if (!session) {
        if (alive) setState({ session: null, role: null, loading: false });
        return;
      }
      if (alive) setState((s) => ({ ...s, session, loading: s.role === null }));
      const role = await fetchRole(session.user.id);
      if (alive) setState({ session, role, loading: false });
    };
    supabase.auth.getSession().then(({ data }) => apply(data.session));
    const { data: sub } = supabase.auth.onAuthStateChange((_e, session) => {
      apply(session);
    });
    return () => {
      alive = false;
      sub.subscription.unsubscribe();
    };
  }, []);

  return <AuthContext.Provider value={state}>{children}</AuthContext.Provider>;
}

export const useAuth = () => useContext(AuthContext);
