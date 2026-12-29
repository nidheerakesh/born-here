import type { Metadata, Viewport } from "next";
import { Bricolage_Grotesque, Figtree } from "next/font/google";
import "./globals.css";

const head = Bricolage_Grotesque({ subsets: ["latin"], weight: ["700"], variable: "--font-head" });
const body = Figtree({ subsets: ["latin"], weight: ["400", "600"], variable: "--font-body" });

const about = "A 3D town where you live one life with your friends. Cook by hand, work, look after your mother. Walk around the first day in your browser.";

export const metadata: Metadata = {
  title: "Born Here",
  description: about,
};
export const viewport: Viewport = { width: "device-width", initialScale: 1, themeColor: "#ffd9a0" };

export default function Layout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${head.variable} ${body.variable}`}>
      <body>{children}</body>
    </html>
  );
}
