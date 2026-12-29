"use client";

import { useEffect, useState } from "react";
import type { World } from "@/world/world";
import { CHAPTERS } from "@/world/story";

const FPS = 24, END = 4;
const starts = CHAPTERS.map((_, i) => CHAPTERS.slice(0, i).reduce((a, c) => a + c.sec, 0));
const LENGTH = CHAPTERS.reduce((a, c) => a + c.sec, 0) + END;

/** Draws the film one still at a time: window.still(n) moves the world to frame n. */
export function Film({ canvas, ready }: { canvas: React.RefObject<HTMLCanvasElement | null>; ready: boolean }) {
  const [t, setT] = useState(0);
  useEffect(() => {
    const w = window as unknown as Record<string, unknown>;
    w.frames = Math.round(LENGTH * FPS);
    w.still = (n: number) => {
      const s = n / FPS, world = (window as unknown as { world: World }).world;
      let i = CHAPTERS.length - 1; while (i > 0 && s < starts[i]) i--;
      const long = i === CHAPTERS.length - 1 ? CHAPTERS[i].sec + END : CHAPTERS[i].sec;
      world.progress = i + Math.min(0.999, (s - starts[i]) / long);
      world.tick(1 / FPS); setT(s);
    };
  }, []);
  let i = CHAPTERS.length - 1; while (i > 0 && t < starts[i]) i--;
  const c = CHAPTERS[i], into = t - starts[i], left = c.sec - into;
  const cut = i === CHAPTERS.length - 1 ? 0.85 * Math.min(1, Math.max(0, (into - 1.8) / 1.4)) : Math.max(0, 1 - into / 0.25, 1 - left / 0.25);
  const show = Math.min(1, Math.max(0, (into - 0.45) / 0.35), Math.max(0, (left - 0.3) / 0.35));
  const last = i === CHAPTERS.length - 1, title = Math.min(1, Math.max(0, (into - 2.6) / 0.9));
  const first = i === 0;
  return (
    <div className="fixed inset-0 overflow-hidden bg-[#161c46]" data-ready={ready}>
      <canvas ref={canvas} className="absolute inset-0 h-full w-full" />
      <div className="absolute inset-0 bg-[#161c46]" style={{ opacity: first ? Math.max(0, 1 - into / 0.6) : cut * 0.55 }} />
      {!last && <p className="absolute bottom-10 left-10 w-max whitespace-pre-line rounded-sm bg-[#fffaf0] px-6 py-4 font-display text-[2.1rem] leading-[1.12] font-bold tracking-tight text-[#2a1d18]" style={{ opacity: show, translate: `0 ${(1 - show) * 10}px` }}>{c.line}</p>}
      {last && <div className="absolute bottom-16 left-14 text-[#fff3dc]" style={{ opacity: title }}><p className="font-display text-[8.5rem] leading-[0.88] font-bold tracking-tighter">Born Here</p><p className="mt-5 text-2xl">In development. Walk around the first day in your browser.</p></div>}
    </div>
  );
}
