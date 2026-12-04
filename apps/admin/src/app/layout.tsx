import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "VyNotes Admin Console",
  description: "Administrative console for VyNotes — your calm, connected workspace.",
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html lang="en">
      <body className="antialiased">{children}</body>
    </html>
  );
}
