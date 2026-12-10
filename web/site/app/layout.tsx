import "./globals.css";
import type { Metadata } from "next";
import { Suspense } from "react";
import FormFeel from "@/components/FormFeel";
import TableCards from "@/components/TableCards";

export const metadata: Metadata = {
  title: { default: "Warcrest: the guild add-on for WoW: Forever", template: "%s · Warcrest" },
  description: "Raid sign-ups, parties, boss plans and loot on the web and in Discord, fed by the Warcrest add-on: real PvP kills, DKP, guild rep and titles from the game.",
  metadataBase: new URL(process.env.SITE_URL || "https://www.warcrest-addon.com"),
  openGraph: { siteName: "Warcrest", type: "website" },
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <head>
        <link rel="preconnect" href="https://fonts.googleapis.com" />
        <link rel="preconnect" href="https://fonts.gstatic.com" crossOrigin="" />
        <link href="https://fonts.googleapis.com/css2?family=Cinzel:wght@600;700&family=Inter:wght@400;500;600;700&family=Space+Grotesk:wght@500;600;700&display=swap" rel="stylesheet" />
      </head>
      <body>{children}<Suspense fallback={null}><FormFeel /></Suspense><TableCards /></body>
    </html>
  );
}
