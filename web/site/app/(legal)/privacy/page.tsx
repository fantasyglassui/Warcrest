import Link from "next/link";
import { DISCORD_URL } from "@/components/SiteChrome";

export const metadata = { title: "Privacy policy · Warcrest" };
const UPDATED = "December 10, 2026";
const EMAIL = "fantasyglassui@gmail.com";

export default function Privacy() {
  return (
    <>
      <p className="eyebrow">Warcrest</p>
      <h1>Privacy policy</h1>
      <p className="muted">Last updated {UPDATED}. This covers the Warcrest website, the Warcrest Discord bot, the Warcrest Companion app and the Warcrest add-on for WoW: Forever, all made by Fantasy Glass UI.</p>

      <h2>The short version</h2>
      <ul>
        <li>We keep what's needed to run your guild's pages and Discord posts, and nothing else.</li>
        <li>No ads, no analytics, no tracking, and we never sell or share your data for marketing.</li>
        <li>The add-on never goes online by itself. Data only reaches the site when someone in your guild uploads it.</li>
        <li>You can delete your account yourself, any time, from <Link href="/me">your page</Link>.</li>
      </ul>

      <h2>What we keep</h2>
      <h3>When you sign in with Discord</h3>
      <p>Your Discord user ID, username, avatar and the email address Discord shares with us. We use them to sign you in, show your name to your guild and match you to your sign-ups from Discord. We don't email you.</p>
      <h3>If you link Battle.net (optional)</h3>
      <p>Your Battle.net account ID, your BattleTag and your WoW characters (name, realm, level, class, guild), read from Blizzard's API. We use them to prove which characters are yours. To remove just the link, ask us; deleting your account removes it too.</p>
      <h3>Guild data</h3>
      <p>What your guild's officers upload from the add-on: character names, ranks, raid attendance, DKP, loot, the guild bank, talents, guild reputation, titles and PvP kills. Also what members enter on the site or through the bot: raid sign-ups, reserves, absences, applications and notes. Each guild decides what's public on its page; the rest only its members can see.</p>
      <h3>The Discord bot</h3>
      <p>For a server that adds it: the server's ID and name, and the channels it was told to post in. When someone clicks a button on a raid post or uses a command, it gets that person's Discord user ID and username, to record the sign-up or answer the command. The bot can't read messages in your channels.</p>
      <h3>Warcrest Companion</h3>
      <p>The app on your computer reads only Warcrest's own saved file in your WoW folder, and sends it to your guild's page with the upload key you gave it. Nothing else on your computer is read or sent. The key is kept on your computer; we keep only a scrambled (hashed) copy to check it.</p>
      <h3>Cookies</h3>
      <p>One cookie, to keep you signed in. Nothing for ads or tracking.</p>

      <h2>Who else handles it</h2>
      <p>Supabase stores the database and handles sign-in. Railway runs the website and the bot. Discord and Blizzard provide sign-in, the bot's connection and game data. Each only handles what it needs to run its part, under its own privacy policy.</p>

      <h2>How long we keep it</h2>
      <p>For as long as your account or your guild's page exists. Deleting your account removes your sign-in, profile and Battle.net link straight away; your characters stay on their guild's roster but no longer point to you, and raids or posts you made for a guild stay without your name. A guild's officers can ask us to remove the whole guild. Removing the bot from your server stops all posting; ask us to forget the server's settings too.</p>

      <h2>Your choices</h2>
      <ul>
        <li>See what's kept about you on <Link href="/me">your page</Link>.</li>
        <li>Delete your account there yourself.</li>
        <li>For a copy of your data, a correction, or anything else, write to <a href={`mailto:${EMAIL}`}>{EMAIL}</a> or ask in our <a href={DISCORD_URL} target="_blank" rel="noopener noreferrer">Discord</a>. We answer within 30 days.</li>
      </ul>

      <h2>Children</h2>
      <p>Warcrest is for people old enough to use Discord where they live (13 or older in most places).</p>

      <h2>Changes</h2>
      <p>If this policy changes, the new one goes here with a new date. Big changes are announced in our Discord.</p>
      <p className="muted small">See also: <Link href="/terms">Terms of service</Link></p>
    </>
  );
}
