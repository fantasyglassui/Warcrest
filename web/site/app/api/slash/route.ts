import { PAGES_DIR } from "@/lib/pagesDir";

// Middleware rewrites "/changelog" here; answer with a redirect to "/changelog/".
// After a rewrite, request.url can still be the address that was asked for,
// so fall back to its own path when ?p= isn't there.
export function GET(request: Request) {
  const u = new URL(request.url);
  const p = u.searchParams.get("p");
  const path = p ?? u.pathname;
  const search = p ? u.searchParams.get("q") || "" : u.search;
  const to = PAGES_DIR.test(path) ? path + "/" + (search.startsWith("?") ? search : "") : "/";
  return new Response(null, { status: 308, headers: { Location: to } });
}
