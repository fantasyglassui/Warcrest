// The main site's pages (changelog, roadmap, other languages, guild boards)
// still live in docs/ and are published by GitHub Pages. Any path this app
// doesn't have is fetched from there, so everything shows at one address.
const PAGES = (process.env.PAGES_ORIGIN || "https://pages.warcrest-addon.com").replace(/\/$/, "");

/** @type {import('next').NextConfig} */
const nextConfig = {
  poweredByHeader: false,
  skipTrailingSlashRedirect: true,
  experimental: { serverActions: { bodySizeLimit: "4mb" } },
  async redirects() {
    return [
      // Old address → the one site.
      { source: "/:path*", has: [{ type: "host", value: "app.warcrest-addon.com" }], destination: "https://www.warcrest-addon.com/:path*", permanent: true },
      // The main site's folders need their slash; without it GitHub Pages
      // would redirect to its own address instead of this one.
      { source: "/:dir(changelog|roadmap|guilds|de|fr|es|img)", destination: "/:dir/", permanent: true },
      { source: "/:lang(de|fr|es)/:dir(changelog|roadmap|guilds)", destination: "/:lang/:dir/", permanent: true },
    ];
  },
  async rewrites() {
    return {
      fallback: [
        { source: "/:path*/", destination: `${PAGES}/:path*/` },
        { source: "/:path*", destination: `${PAGES}/:path*` },
      ],
    };
  },
};
export default nextConfig;
