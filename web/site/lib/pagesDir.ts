// The main site's folders (served from GitHub Pages, see next.config.mjs).
// Asked for without their trailing slash, Pages would redirect to its own
// address, so the site adds the slash itself.
export const PAGES_DIR = /^\/(?:(?:de|fr|es)(?:\/(?:changelog|roadmap))?|changelog|roadmap|guilds|img)$/;
