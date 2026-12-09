import { createServerClient } from "@supabase/ssr";
import { NextResponse, type NextRequest } from "next/server";

import { PAGES_DIR } from "@/lib/pagesDir";

export async function middleware(request: NextRequest) {
  if (PAGES_DIR.test(request.nextUrl.pathname)) {
    const { pathname, search } = request.nextUrl;
    const to = new URL("/api/slash", request.url);
    to.searchParams.set("p", pathname);
    if (search) to.searchParams.set("q", search);
    return NextResponse.rewrite(to);
  }
  // Keeps the Discord sign-in fresh on every page load. Not on /login or
  // /auth/callback: refreshing there can rewrite the sign-in cookies mid-flow.
  let response = NextResponse.next({ request });
  const supabase = createServerClient(process.env.NEXT_PUBLIC_SUPABASE_URL!, process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!, {
    cookies: {
      getAll: () => request.cookies.getAll(),
      setAll: (list) => {
        for (const { name, value } of list) request.cookies.set(name, value);
        response = NextResponse.next({ request });
        for (const { name, value, options } of list) response.cookies.set(name, value, options);
      },
    },
  });
  await supabase.auth.getUser();
  return response;
}

export const config = {
  matcher: ["/((?!_next/static|_next/image|favicon.ico|api/|login|auth/|bnet/|link/|.*\\.(?:png|svg|ico|ps1|sh)$).*)"],
};
