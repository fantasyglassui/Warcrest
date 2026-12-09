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
      // Old address → the one site. Not /api/: companion apps set up with the
      // old address keep uploading there (not every client follows a redirect on a POST).
      { source: "/:path((?!api/).*)", has: [{ type: "host", value: "app.warcrest-addon.com" }], destination: "https://www.warcrest-addon.com/:path", permanent: true },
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
