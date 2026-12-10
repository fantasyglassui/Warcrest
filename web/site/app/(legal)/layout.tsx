import { SiteHeader, SiteFooter } from "@/components/SiteChrome";

export default function Layout({ children }: { children: React.ReactNode }) {
  return (
    <>
      <div style={{ borderBottom: "1px solid var(--line)", background: "var(--sidebar)" }}><SiteHeader /></div>
      <main className="main legal" style={{ maxWidth: 760, margin: "0 auto" }}>{children}</main>
      <SiteFooter />
    </>
  );
}
