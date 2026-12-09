import Link from "next/link";

export default function NoData({ slug }: { slug: string }) {
  return (
    <div className="card">
      <h2>No data yet</h2>
      <p className="muted">Nobody has uploaded from the add-on yet. In game, type <code>/wc export</code>, copy the box, and paste it on the <Link href={`/g/${slug}/upload`}>Upload</Link> page. Or set up the companion app to do it for you.</p>
    </div>
  );
}
