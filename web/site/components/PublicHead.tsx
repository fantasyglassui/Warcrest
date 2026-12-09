export default function PublicHead({ label, title, children }: { label?: string; title: string; children?: React.ReactNode }) {
  return <div className="head"><div>{label && <div className="label">{label}</div>}<h1>{title}</h1></div>{children}</div>;
}
