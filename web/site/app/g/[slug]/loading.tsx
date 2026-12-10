// Shown the moment you click to another guild page, while it loads.
export default function Loading() {
  return (
    <div className="sk" aria-busy="true" aria-label="Loading">
      <div className="sk-line" style={{ width: 120, height: 12 }} />
      <div className="sk-line" style={{ width: 260, height: 30, margin: "10px 0 22px" }} />
      <div className="grid cols-2">
        {[0, 1].map((i) => (
          <div key={i} className="card">
            <div className="sk-line" style={{ width: "40%", height: 16, marginBottom: 14 }} />
            {[0, 1, 2, 3, 4].map((j) => <div key={j} className="sk-line" style={{ width: `${90 - j * 9}%`, height: 12, margin: "10px 0" }} />)}
          </div>
        ))}
      </div>
    </div>
  );
}
