"use client";

import { useEffect, useRef, useState } from "react";
import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils";
import { STYLES } from "@/lab/styles";
import type { Stage } from "@/lab/stage";
import { TownPage } from "../town-page";

const PARTS = [["move", "Ways of moving"], ["stove", "Cooking"], ["walk", "The town"]] as const;
const MOVES = [["walk_happy", "Walk"], ["run", "Run"], ["wave", "Wave"], ["laugh", "Laugh"], ["talk_hands", "Talk"], ["cough_sit", "Cough"]];
const WHO = [["you", "You"], ["rosa", "Rosa"], ["omar", "Omar"], ["mia", "Mia"]];

function Choice({ label, all, now, onPick }: { label: string; all: (readonly [string, string])[] | string[][]; now: string; onPick: (id: string) => void }) {
  return (
    <div role="radiogroup" aria-label={label} className="flex max-w-full gap-1 overflow-x-auto sm:flex-wrap">
      {all.map(([id, name]) => <Button key={id} role="radio" aria-checked={now === id} size="sm" variant={now === id ? "chosen" : "outline"} onClick={() => onPick(id)}>{name}</Button>)}
    </div>
  );
}

function Movement() {
  const canvas = useRef<HTMLCanvasElement>(null), cells = useRef<(HTMLDivElement | null)[]>([]), stage = useRef<Stage | null>(null), drag = useRef<number | null>(null);
  const [share, setShare] = useState(0), [state, setState] = useState<"loading" | "ready" | "failed">("loading");
  const [who, setWho] = useState("you"), [move, setMove] = useState("walk_happy"), [only, setOnly] = useState<number | null>(null);
  const [slow, setSlow] = useState(false), [big, setBig] = useState(true), [face, setFace] = useState(false), [paused, setPaused] = useState(false);

  useEffect(() => {
    let gone = false, frame = 0, last = 0;
    if (matchMedia("(prefers-reduced-motion: reduce)").matches) setPaused(true);
    (async () => {
      const { Stage } = await import("@/lab/stage"); if (gone) return;
      const s = new Stage(canvas.current!); stage.current = s; await s.load("3d", (x) => !gone && setShare(x)); if (gone) return;
      (window as unknown as { stage: Stage }).stage = s; setState("ready");
      const loop = (t: number) => { frame = requestAnimationFrame(loop); const dt = Math.min(0.1, (t - last) / 1000 || 0.016); last = t; s.frame(dt, cells.current.map((c) => c?.getBoundingClientRect() ?? null)); };
      frame = requestAnimationFrame(loop);
    })().catch((e) => { console.error(e); if (!gone) setState("failed"); });
    return () => { gone = true; cancelAnimationFrame(frame); stage.current?.renderer.dispose(); };
  }, []);
  useEffect(() => { const s = stage.current; if (s) Object.assign(s, { slow, big, face, paused }); }, [slow, big, face, paused, state]);
  useEffect(() => { if (state === "ready") stage.current?.show(who, move).catch(() => setState("failed")); }, [who, move, state]);

  return (
    <div className="flex min-h-0 flex-1 flex-col">
      <div className="flex flex-wrap items-center gap-x-5 gap-y-2 border-b border-border px-3 py-2 sm:px-5">
        <Choice label="What they do" all={MOVES} now={move} onPick={setMove} />
        <Choice label="Who" all={WHO} now={who} onPick={setWho} />
        <div className="flex max-w-full gap-1 overflow-x-auto sm:flex-wrap">
          <Button size="sm" variant={paused ? "chosen" : "outline"} aria-pressed={paused} onClick={() => setPaused(!paused)}>Pause</Button>
          <Button size="sm" variant={slow ? "chosen" : "outline"} aria-pressed={slow} onClick={() => setSlow(!slow)}>Slow motion</Button>
          <Button size="sm" variant={face ? "chosen" : "outline"} aria-pressed={face} onClick={() => setFace(!face)}>Face</Button>
          <Button size="sm" variant={big ? "chosen" : "outline"} aria-pressed={big} onClick={() => setBig(!big)}>Bigger head</Button>
        </div>
      </div>
      <div className="relative min-h-0 flex-1">
        <canvas ref={canvas} role="img" aria-label="The same person moving in four styles, side by side" className="absolute inset-0 h-full w-full" />
        <div className={cn("absolute inset-0 grid touch-none", only === null ? "grid-cols-2 grid-rows-2 lg:grid-cols-4 lg:grid-rows-1" : "grid-cols-1")}
          onPointerDown={(e) => { if (!(e.target as HTMLElement).closest("button")) { drag.current = e.clientX; e.currentTarget.setPointerCapture(e.pointerId); } }}
          onPointerMove={(e) => { if (drag.current !== null && stage.current) { stage.current.yaw -= (e.clientX - drag.current) * 0.01; drag.current = e.clientX; } }}
          onPointerUp={() => (drag.current = null)} onPointerCancel={() => (drag.current = null)}>
          {STYLES.map((s, i) => (only === null || only === i) && (
            <div key={s.id} className="flex min-h-0 min-w-0 flex-col">
              <div ref={(el) => { cells.current[i] = el; }} className="min-h-0 flex-1 cursor-ew-resize" style={state === "ready" ? undefined : { background: s.colour }} />
              <div className="border-t border-r border-border bg-background p-3 sm:px-5 lg:min-h-29">
                <div className="flex items-center justify-between gap-2">
                  <h2 className="!text-lg !leading-tight !tracking-normal">{i + 1}. {s.name}</h2>
                  <Button size="sm" variant="outline" className="shrink-0" aria-label={only === null ? `See ${s.name} alone` : "Back to all four"} onClick={() => setOnly(only === null ? i : null)}>{only === null ? "Alone" : "All four"}</Button>
                </div>
                <p className={cn("mt-1 text-sm leading-snug text-muted-foreground", only === null && "hidden sm:block")}>{s.about}</p>
              </div>
            </div>
          ))}
        </div>
        {state !== "ready" && <p aria-live="polite" className="absolute top-3 left-3 rounded bg-foreground px-4 py-2 text-background">{state === "failed" ? "3D could not start here" : `Opening, ${Math.round(share * 100)}%`}</p>}
      </div>
    </div>
  );
}

export default function TestRoom() {
  const [part, setPart] = useState<(typeof PARTS)[number][0]>("move");
  return (
    <div className="flex h-svh flex-col bg-background">
      <header className="relative z-30 flex flex-wrap items-center gap-x-6 gap-y-2 border-b border-border bg-background px-3 py-2 sm:px-5">
        <h1 className="!text-xl !leading-tight !tracking-normal">Test room</h1>
        <nav aria-label="Parts to test" className="flex flex-wrap gap-1">
          {PARTS.map(([id, name]) => <Button key={id} size="sm" variant={part === id ? "chosen" : "outline"} aria-current={part === id ? "page" : undefined} onClick={() => setPart(id)}>{name}</Button>)}
        </nav>
      </header>
      {part === "move" ? <Movement /> : <div key={part} className="relative min-h-0 flex-1 [contain:layout_paint]"><TownPage only={part} /></div>}
    </div>
  );
}
