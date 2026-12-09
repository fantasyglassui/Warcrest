import "./globals.css";
import type { Metadata } from "next";

export const metadata: Metadata = {
  title: "Warcrest",
  description: "Your guild, outside the game: raids, sign-ups, DKP, PvP and rep from the Warcrest add-on.",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
