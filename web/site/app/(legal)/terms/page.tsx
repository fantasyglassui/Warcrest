import Link from "next/link";
import { DISCORD_URL } from "@/components/SiteChrome";

export const metadata = { title: "Terms of service · Warcrest" };
const UPDATED = "December 10, 2026";
const EMAIL = "fantasyglassui@gmail.com";

export default function Terms() {
  return (
    <>
      <p className="eyebrow">Warcrest</p>
      <h1>Terms of service</h1>
      <p className="muted">Last updated {UPDATED}. These terms cover the Warcrest website, Discord bot, Companion app and add-on, made by Fantasy Glass UI. By using them you agree to these terms.</p>

      <h2>What Warcrest is</h2>
      <p>Free tools for running a WoW: Forever guild: a website, a Discord bot, a desktop uploader and an in-game add-on. Warcrest isn't made by or connected to Blizzard Entertainment or Discord. World of Warcraft and Blizzard are trademarks of Blizzard Entertainment, Inc.</p>

      <h2>Using it</h2>
      <ul>
        <li>Follow Discord's and Blizzard's own terms while using Warcrest.</li>
        <li>Only upload your own guild's data, and only add the bot to servers you're allowed to manage.</li>
        <li>Don't use Warcrest to harass anyone, post anything illegal, or pretend to be someone else.</li>
        <li>Don't try to break, overload or get around the limits of the site or the bot.</li>
      </ul>
      <p>Guild owners and officers are responsible for what their guild posts and for who they let in.</p>

      <h2>Your content</h2>
      <p>What you and your guild put on Warcrest stays yours. You let us store and show it so the tools work: on your guild's pages, in your Discord server and in the add-on. How we handle it is in the <Link href="/privacy">privacy policy</Link>.</p>

      <h2>Ending things</h2>
      <p>You can stop any time: delete your account on <Link href="/me">your page</Link> and remove the bot from your server. We may remove a guild, an account or a server from Warcrest if it breaks these terms.</p>

      <h2>No guarantees</h2>
      <p>Warcrest is free and provided as it is. We work to keep it running and your data safe, but we can't promise it will always be available or free of mistakes. As far as the law allows, we aren't liable for lost data, missed raids or other losses from using it. The add-on and Companion source code is under the MIT license, which has its own terms.</p>

      <h2>Changes</h2>
      <p>If these terms change, the new version goes here with a new date. Big changes are announced in our Discord.</p>

      <h2>Contact</h2>
      <p><a href={`mailto:${EMAIL}`}>{EMAIL}</a> or our <a href={DISCORD_URL} target="_blank" rel="noopener noreferrer">Discord</a>.</p>
    </>
  );
}
