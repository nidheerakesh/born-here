"use client";

import { useEffect, useRef, useState } from "react";
import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils";
import { STYLES } from "@/lab/styles";
import { has3d } from "@/world/gl";
import type { Stage } from "@/lab/stage";
import { TownPage } from "../town-page";

const PARTS = [["move", "Ways of moving"], ["stove", "Cooking"], ["walk", "The town"]] as const;
const MOVES = [["walk_happy", "Walk"], ["run", "Run"], ["wave", "Wave"], ["laugh", "Laugh"], ["talk_hands", "Talk"], ["cough_sit", "Cough"]];
const WHO = [["you", "You"], ["rosa", "Rosa"], ["omar", "Omar"], ["mia", "Mia"]];

function Choice({ label, all, now, onPick }: { label: string; all: (readonly [string, string])[] | string[][]; now: string; onPick: (id: string) => void }) {
  return (<>
    <label className="flex min-w-28 flex-1 flex-col text-sm text-muted-foreground sm:hidden">{label}
      <select value={now} onChange={(e) => onPick(e.target.value)} className="min-h-11 w-full rounded border border-foreground/30 bg-background px-3 text-base font-semibold text-foreground">
        {all.map(([id, name]) => <option key={id} value={id}>{name}</option>)}
      </select>
    </label>
    <div role="radiogroup" aria-label={label} className="hidden flex-wrap gap-1 sm:flex">
      {all.map(([id, name]) => <Button key={id} role="radio" aria-checked={now === id} size="sm" variant={now === id ? "chosen" : "outline"} onClick={() => onPick(id)}>{name}</Button>)}
    </div>
  </>);
}

/** One style out of the recorded strip of four, for browsers without 3D. */
function Recorded({ src, i, slow, paused }: { src: string; i: number; slow: boolean; paused: boolean }) {
  const v = useRef<HTMLVideoElement>(null);
  useEffect(() => { const e = v.current!; e.playbackRate = slow ? 0.3 : 1; if (paused) e.pause(); else e.play().catch(() => {}); }, [slow, paused, src]);
  return (
    <div className="absolute inset-y-0 left-1/2 aspect-[4/5] -translate-x-1/2 overflow-hidden [clip-path:inset(0_1.5%)]">
      <video ref={v} key={src} src={src} muted loop playsInline autoPlay preload="auto" aria-hidden className="absolute top-0 h-full w-[400%] max-w-none" style={{ left: `${i * -100}%` }} />
    </div>
  );
}

function Movement() {
  const canvas = useRef<HTMLCanvasElement>(null), cells = useRef<(HTMLDivElement | null)[]>([]), stage = useRef<Stage | null>(null), drag = useRef<number | null>(null);
  const [share, setShare] = useState(0), [state, setState] = useState<"loading" | "ready" | "recorded">("loading");
  const [why, setWhy] = useState("");
  const [who, setWho] = useState("you"), [move, setMove] = useState("walk_happy"), [only, setOnly] = useState<number | null>(null);
  const [slow, setSlow] = useState(false), [big, setBig] = useState(true), [face, setFace] = useState(false), [paused, setPaused] = useState(false);

  useEffect(() => {
    let gone = false, frame = 0, last = 0;
    if (matchMedia("(prefers-reduced-motion: reduce)").matches) setPaused(true);
    (async () => {
      if (!has3d()) { setWhy("3D graphics are off in this browser"); setState("recorded"); return; }
      const { Stage } = await import("@/lab/stage"); if (gone) return;
      const s = new Stage(canvas.current!); stage.current = s; await s.load("3d", (x) => !gone && setShare(x)); if (gone) return;
      (window as unknown as { stage: Stage }).stage = s; setState("ready");
      const loop = (t: number) => { frame = requestAnimationFrame(loop); const dt = Math.min(0.1, (t - last) / 1000 || 0.016); last = t; s.frame(dt, cells.current.map((c) => c?.getBoundingClientRect() ?? null)); };
      frame = requestAnimationFrame(loop);
    })().catch((e) => { console.error(e); if (!gone) { setWhy(`3D did not start here (${String(e?.message ?? e).slice(0, 90)})`); setState("recorded"); } });
    return () => { gone = true; cancelAnimationFrame(frame); const r = stage.current?.renderer; r?.dispose(); r?.forceContextLoss(); };
  }, []);
  useEffect(() => { const s = stage.current; if (s) Object.assign(s, { slow, big, face, paused }); }, [slow, big, face, paused, state]);
  useEffect(() => { if (state === "ready") stage.current?.show(who, move).catch((e) => { setWhy(`3D stopped (${String(e?.message ?? e).slice(0, 90)})`); setState("recorded"); }); }, [who, move, state]);

  return (
    <div className="flex min-h-0 flex-1 flex-col">
      <div className="flex flex-wrap items-end gap-x-3 gap-y-2 border-b border-border px-3 py-2 sm:px-5">
        <Choice label="Movement" all={MOVES} now={move} onPick={setMove} />
        <Choice label="Person" all={WHO} now={who} onPick={setWho} />
        <div className="flex flex-wrap gap-1">
          <Button size="sm" variant={paused ? "chosen" : "outline"} aria-pressed={paused} onClick={() => setPaused(!paused)}>Pause</Button>
          <Button size="sm" variant={slow ? "chosen" : "outline"} aria-pressed={slow} onClick={() => setSlow(!slow)}>Slow</Button>
          {state !== "recorded" && <><Button size="sm" variant={face ? "chosen" : "outline"} aria-pressed={face} onClick={() => setFace(!face)}>Face</Button>
          <Button size="sm" variant={big ? "chosen" : "outline"} aria-pressed={big} onClick={() => setBig(!big)}>Big head</Button></>}
        </div>
      </div>
      {state === "recorded" && <p className="max-w-none border-b border-border px-3 py-2 text-sm sm:px-5">{why}, so these are recordings. Where 3D works, you can also turn people around.</p>}
      <div className="relative min-h-0 flex-1">
        <canvas ref={canvas} role="img" aria-label="The same person moving in four styles, side by side" className="absolute inset-0 h-full w-full" />
        <div className={cn("absolute inset-0 grid touch-none", only === null ? "grid-cols-2 grid-rows-2 lg:grid-cols-4 lg:grid-rows-1" : "grid-cols-1")}
          onPointerDown={(e) => { if (!(e.target as HTMLElement).closest("button")) { drag.current = e.clientX; e.currentTarget.setPointerCapture(e.pointerId); } }}
          onPointerMove={(e) => { if (drag.current !== null && stage.current) { stage.current.yaw -= (e.clientX - drag.current) * 0.01; drag.current = e.clientX; } }}
          onPointerUp={() => (drag.current = null)} onPointerCancel={() => (drag.current = null)}>
          {STYLES.map((s, i) => (only === null || only === i) && (
            <div key={s.id} className="flex min-h-0 min-w-0 flex-col">
              <div ref={(el) => { cells.current[i] = el; }} className={cn("relative min-h-0 flex-1 overflow-hidden", state === "ready" && "cursor-ew-resize")} style={state === "ready" ? undefined : { background: s.colour }}>
                {state === "recorded" && <Recorded src={`moves/${who}_${move}.mp4`} i={i} slow={slow} paused={paused} />}
              </div>
              <div className="border-t border-r border-border bg-background px-2.5 py-2 sm:px-5 sm:py-3 lg:min-h-29">
                <div className="flex items-center justify-between gap-2">
                  <h2 className="!text-base !leading-tight sm:!text-lg !tracking-normal">{i + 1}. {s.name}</h2>
                  <Button size="sm" variant="outline" className="shrink-0 !px-2.5" aria-label={only === null ? `See ${s.name} alone` : "Back to all four"} onClick={() => setOnly(only === null ? i : null)}>{only === null ? "Alone" : "All four"}</Button>
                </div>
                <p className={cn("mt-1 text-sm leading-snug text-muted-foreground", only === null && "hidden sm:block")}>{s.about}</p>
              </div>
            </div>
          ))}
        </div>
        {state === "loading" && <p aria-live="polite" className="absolute top-3 left-3 rounded bg-foreground px-4 py-2 text-background">{`Opening, ${Math.round(share * 100)}%`}</p>}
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
