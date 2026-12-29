"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { Volume2, VolumeX } from "lucide-react";
import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils";
import type { Hud, World } from "@/world/world";
import { CHAPTERS } from "@/world/story";
import { PlayHud } from "./hud";
import { Film } from "./film";

const REPO = "https://github.com/nidheerakesh/born-here";

const NOW: [string, string][] = [
  ["Working and tested", "Cooking from raw food to burnt food. Hunger, sleep, illness and care. People who fall over get found and nursed. Money, shops, jobs and rent."],
  ["Being built now", "The people and how they move. Neighbours who remember what you did. The town's houses, tools and food."],
  ["Next", "Rain, fishing, music and swimming. Saving the town. Playing it on your own computer."],
  ["Later", "Up to 20 friends in one town. A list of things to build and own, from a shop to a petrol pump. School, farming, cars."],
];

/** The whole page, or one part of the game on its own when `only` is set. */
export function TownPage({ only }: { only?: "stove" | "walk" }) {
  const canvas = useRef<HTMLCanvasElement>(null), story = useRef<HTMLDivElement>(null), song = useRef<HTMLAudioElement>(null);
  const world = useRef<World | null>(null);
  const [share, setShare] = useState(0);
  const [state, setState] = useState<"loading" | "ready" | "failed">("loading");
  const [why, setWhy] = useState("");
  const [playing, setPlaying] = useState(false);
  const [sound, setSound] = useState(false);
  const [film, setFilm] = useState(false);
  const [hud, setHud] = useState<Hud | null>(null);
  const seen = useRef(true), back = useRef(0);

  useEffect(() => {
    const asFilm = new URLSearchParams(location.search).has("film");
    if (asFilm) setFilm(true);
    let gone = false, frame = 0, last = 0, w: World | null = null;
    const calm = matchMedia("(prefers-reduced-motion: reduce)").matches;
    const small = Math.min(innerWidth, innerHeight) < 600 || (navigator.hardwareConcurrency ?? 8) <= 4;
    const fit = () => { w?.resize(innerWidth, canvas.current?.clientHeight || innerHeight, devicePixelRatio); };
    const start = async () => {
      const { World } = await import("@/world/world");
      if (gone) return;
      w = new World(canvas.current!, { low: small && !asFilm, film: asFilm });
      world.current = w; w.onHud = setHud; fit();
      await w.load("3d", (s) => !gone && setShare(s));
      if (gone) return;
      if (asFilm) { (window as unknown as { world: World }).world = w; setState("ready"); return; }
      const loop = (t: number) => {
        frame = requestAnimationFrame(loop);
        const dt = Math.min(w!.mode === "story" ? 0.2 : 0.1, (t - last) / 1000 || 0.016); last = t;
        if (w!.mode === "story") {
          const box = story.current!.getBoundingClientRect();
          seen.current = box.bottom > 0;
          if (!seen.current) return;
          // Every chapter is 150 high, the last one 170 with 100 of it on screen at the end.
          const at = Math.max(0, -box.top / ((box.height * 150) / (CHAPTERS.length * 150 + 20))), n = CHAPTERS.length - 1;
          const p = Math.min(CHAPTERS.length - 0.001, at < n ? at : n + (at - n) * 2.1);
          w!.progress = calm ? Math.floor(p) + 0.5 : w!.progress + (p - w!.progress) * (1 - Math.exp(-dt * 9));
        }
        w!.tick(dt);
      };
      (window as unknown as { bornHere: World }).bornHere = w;
      if (only) { if (only === "stove") w.toStove(); else w.toPlay(); setPlaying(true); }
      w.tick(0.016); setState("ready"); frame = requestAnimationFrame(loop);
    };
    start().catch((e) => { console.error(e); if (!gone) { setWhy(/WebGL/.test(String(e?.message)) ? "3D graphics are switched off in this browser." : `It did not start (${String(e?.message ?? e).slice(0, 90)}).`); setState("failed"); } });
    addEventListener("resize", fit);
    return () => { gone = true; cancelAnimationFrame(frame); removeEventListener("resize", fit); w?.renderer.dispose(); w?.renderer.forceContextLoss(); };
  }, [only]);

  const enter = useCallback(() => {
    if (!world.current) return;
    back.current = scrollY; world.current.toPlay(); setPlaying(true);
    (document.activeElement as HTMLElement | null)?.blur();
  }, []);
  const leave = useCallback(() => { world.current?.toStory(); setPlaying(false); requestAnimationFrame(() => scrollTo({ top: back.current, behavior: "instant" })); }, []);

  const again = () => { const w = world.current; if (only === "stove") w?.toStove(); else w?.toPlay(); };

  useEffect(() => {
    if (!playing) return;
    const w = world.current!;
    const known = ["w", "a", "s", "d", "arrowup", "arrowdown", "arrowleft", "arrowright", "shift"];
    const down = (e: KeyboardEvent) => {
      const k = e.key.toLowerCase();
      if (known.includes(k)) { w.keys.add(k); if (k.startsWith("arrow")) e.preventDefault(); }
      if (k === "e" && !e.repeat) w.act();
      if (k === "escape") { if (w.hud.cooking) w.leaveStove(); else if (w.hud.stall) w.closeStall(); }
    };
    const up = (e: KeyboardEvent) => w.keys.delete(e.key.toLowerCase());
    const clear = () => w.keys.clear();
    addEventListener("keydown", down); addEventListener("keyup", up); addEventListener("blur", clear);
    document.documentElement.style.overflow = "hidden";
    return () => { removeEventListener("keydown", down); removeEventListener("keyup", up); removeEventListener("blur", clear); clear(); document.documentElement.style.overflow = ""; };
  }, [playing]);

  const music = () => { const a = song.current!; if (sound) a.pause(); else { a.volume = 0.55; a.play().catch(() => {}); } setSound(!sound); };
  const drag = useRef<{ id: number; x: number; y: number } | null>(null);
  if (film) return <Film canvas={canvas} ready={state === "ready"} />;

  const playButton = (
    <Button onClick={enter} disabled={state !== "ready"} aria-describedby="load">
      {state === "ready" ? "Play the first day" : state === "failed" ? "3D could not start here" : `Opening the town, ${Math.round(share * 100)}%`}
    </Button>
  );

  return (
    <>
      <canvas ref={canvas} aria-label="A small, colourful 3D town" role="img"
        className={cn("fixed inset-0 h-lvh w-full bg-cover bg-center", playing ? "z-10 cursor-grab touch-none active:cursor-grabbing" : "z-0", only ? "h-full" : playing && "h-svh")} style={{ backgroundImage: "url(poster.webp)" }}
        onPointerDown={(e) => { if (playing) { drag.current = { id: e.pointerId, x: e.clientX, y: e.clientY }; e.currentTarget.setPointerCapture(e.pointerId); } }}
        onPointerMove={(e) => { const d = drag.current; if (d && d.id === e.pointerId) { world.current?.orbit(e.clientX - d.x, e.clientY - d.y); d.x = e.clientX; d.y = e.clientY; } }}
        onPointerUp={() => (drag.current = null)} onPointerCancel={() => (drag.current = null)}
        onWheel={(e) => playing && world.current?.zoom(e.deltaY * 0.004)} />
      <audio ref={song} src="tune.mp3" loop preload="none" />

      {playing && hud && world.current && <PlayHud hud={hud} world={world.current} onLeave={only ? again : leave} leaveLabel={only ? "Start again" : "Leave town"} />}
      {only && state !== "ready" && <p className="fixed inset-x-0 bottom-8 z-20 mx-auto w-fit max-w-[88%] rounded bg-background px-4 py-2">{state === "failed" ? `This part needs 3D. ${why}` : `Opening, ${Math.round(share * 100)}%`}</p>}

      {!only && <div inert={playing} className={cn("relative z-10", playing && "invisible")}>
        <header className="pointer-events-none absolute inset-x-0 top-0 z-20 flex justify-end gap-2 p-3 sm:fixed sm:p-5">
          <Button variant="outline" size="icon" className="pointer-events-auto" onClick={music} aria-pressed={sound} aria-label="Music">{sound ? <Volume2 aria-hidden className="size-5" /> : <VolumeX aria-hidden className="size-5" />}</Button>
        </header>

        <main>
          <div ref={story}>
            <section className="flex h-[150svh] items-start px-4 pt-[7svh] sm:px-10 lg:px-16">
              <div className="max-w-3xl">
                <h1 className="text-foreground">Born Here</h1>
                <div className="mt-5 max-w-md rounded border border-border bg-background p-5">
                  <p className="text-lg leading-snug">A shared 3D town where you live one ordinary life. Cook, work, look after your mother, know your neighbours. Nobody tells you what to do next.</p>
                  <div className="mt-4 flex flex-wrap gap-2.5">{playButton}<Button asChild variant="outline"><a href="#film">Watch the story</a></Button></div>
                  {state === "failed" && <p id="load" className="mt-3 text-sm text-muted-foreground">{why} The film below shows the same day.</p>}
                </div>
              </div>
            </section>

            {CHAPTERS.slice(1, -1).map((c) => (
              <section key={c.id} className={cn("flex h-[150svh] items-end px-4 pb-[58svh] sm:pb-[55svh] sm:px-10 lg:px-16", c.side === "right" ? "sm:justify-end" : "", c.hour >= 18 && "night")}>
                <div className="max-w-[25rem] rounded border border-border bg-background p-5 text-foreground sm:p-6">
                  <h2>{c.title}</h2>
                  <p className="mt-3">{c.text}</p>
                </div>
              </section>
            ))}

            <section className="night flex h-[170svh] items-end px-4 pb-[12svh] sm:px-10 lg:px-16">
              <div className="max-w-[30rem] rounded border border-border bg-background p-5 text-foreground sm:p-6">
                <h2>Then live there with friends</h2>
                <p className="mt-3">You&apos;ll make a town, invite up to 20 people, and set its rules. Build a shop or a petrol pump, own it, hire each other. Players never die of old age. They just live.</p>
                <p className="mt-3 text-muted-foreground">Planned. Today&apos;s town is for one.</p>
                <div className="mt-5">{playButton}</div>
              </div>
            </section>
          </div>

          <div className="night bg-background text-foreground">
            <section id="film" className="mx-auto max-w-6xl scroll-mt-6 px-4 pt-20 sm:px-10 sm:pt-28">
              <h2>One day, in a minute</h2>
              <video onPlay={() => { song.current?.pause(); setSound(false); }} controls playsInline preload="none" poster="film.webp" src="film.mp4" className="mt-6 aspect-video w-full rounded border border-border bg-card" aria-label="A one minute film of the first day, with captions on screen and music" />
              <p className="mt-3 text-muted-foreground">Captions are on screen, so it works without sound.</p>
            </section>

            <section className="mx-auto max-w-6xl px-4 py-20 sm:px-10 sm:py-28 lg:grid lg:grid-cols-[1fr_1.6fr] lg:gap-16">
              <div>
                <h2>How far along it is</h2>
                <p className="mt-4 text-muted-foreground">There&apos;s nothing to download yet. The town on this page is a small stand-in made for the browser. Its cooking rules and its people come from the real game.</p>
              </div>
              <dl className="mt-10 divide-y divide-border border-y border-border lg:mt-0">
                {NOW.map(([k, v]) => <div key={k} className="grid gap-1 py-5 sm:grid-cols-[11rem_1fr] sm:gap-6"><dt className="font-semibold">{k}</dt><dd className="max-w-[62ch] text-muted-foreground">{v}</dd></div>)}
              </dl>
            </section>

            <footer className="border-t border-border">
              <div className="mx-auto flex max-w-6xl flex-col gap-6 px-4 py-10 sm:flex-row sm:items-end sm:justify-between sm:px-10">
                <p className="max-w-[58ch] text-sm text-muted-foreground">Bodies made with MakeHuman (CC0). Some movements start from the CMU motion capture library. The tune was written for this page.</p>
                <Button asChild variant="outline"><a href={REPO}>Follow it on GitHub</a></Button>
              </div>
            </footer>
          </div>
        </main>
      </div>}
    </>
  );
}
