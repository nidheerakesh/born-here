"use client";

import { useEffect, useRef } from "react";
import { X } from "lucide-react";
import { Button } from "@/components/ui/button";
import type { Hud, World } from "@/world/world";

const clock = (h: number) => `${String(Math.floor(h) % 24).padStart(2, "0")}:${String(Math.floor((h % 1) * 6) * 10).padStart(2, "0")}`;
const hunger = (n: number) => (n > 70 ? "Full" : n > 45 ? "Fine" : n > 22 ? "Hungry" : "Very hungry");
const well = (n: number) => (n >= 74 ? "On her feet" : n >= 40 ? "Coughing" : "Very ill");

function Fact({ name, value, share }: { name: string; value: string; share?: number }) {
  return (
    <div className="min-w-0 border-l border-border px-3 first:border-l-0 sm:px-4">
      <dt className="text-sm leading-tight text-muted-foreground">{name}</dt>
      <dd className="font-semibold leading-tight whitespace-nowrap tabular-nums">{value}</dd>
      {share !== undefined && <span aria-hidden className="mt-1 block h-1 w-full rounded-sm bg-border"><span className="block h-1 rounded-sm bg-foreground" style={{ width: `${share}%` }} /></span>}
    </div>
  );
}

function Stick({ world }: { world: World }) {
  const knob = useRef<HTMLSpanElement>(null), pad = useRef<HTMLDivElement>(null);
  const move = (e: React.PointerEvent) => {
    const r = pad.current!.getBoundingClientRect(), k = r.width / 2;
    let x = (e.clientX - r.left - k) / (k * 0.75), y = (e.clientY - r.top - k) / (k * 0.75);
    const l = Math.max(1, Math.hypot(x, y)); x /= l; y /= l;
    world.stick = { x, y };
    knob.current!.style.transform = `translate(${x * k * 0.55}px, ${y * k * 0.55}px)`;
  };
  const end = () => { world.stick = { x: 0, y: 0 }; if (knob.current) knob.current.style.transform = ""; };
  return (
    <div ref={pad} aria-hidden className="pointer-events-auto absolute bottom-6 left-5 hidden size-32 touch-none items-center justify-center rounded-full border border-foreground/40 bg-background/50 pointer-coarse:flex"
      onPointerDown={(e) => { e.currentTarget.setPointerCapture(e.pointerId); move(e); }} onPointerMove={(e) => { if (e.buttons) move(e); }} onPointerUp={end} onPointerCancel={end}>
      <span ref={knob} className="size-12 rounded-full bg-foreground" />
    </div>
  );
}

function Panel({ title, onClose, closeLabel, children }: { title: string; onClose: () => void; closeLabel: string; children: React.ReactNode }) {
  const box = useRef<HTMLElement>(null);
  useEffect(() => { box.current?.focus(); }, []);
  return (
    <section ref={box} tabIndex={-1} aria-label={title} className="pointer-events-auto absolute inset-x-3 bottom-3 max-h-[52svh] overflow-y-auto rounded border border-border bg-background p-4 outline-none sm:inset-x-auto sm:right-5 sm:bottom-5 sm:max-h-[80svh] sm:w-[22rem] sm:p-5">
      <div className="mb-3 flex items-center justify-between gap-3">
        <h2 className="text-xl">{title}</h2>
        <Button variant="outline" size="icon" aria-label={closeLabel} onClick={onClose}><X aria-hidden className="size-5" /></Button>
      </div>
      {children}
    </section>
  );
}

export function PlayHud({ hud: h, world, onLeave, leaveLabel = "Leave town" }: { hud: Hud; world: World; onLeave: () => void; leaveLabel?: string }) {
  const b = h.bag, c = h.cooking;
  const things: [Parameters<World["addToPot"]>[0], string, string, boolean][] = [
    ["rice", "Rice, 50 g", `${b.rice} g left`, b.rice >= 50],
    ["water", "Water, 100 ml", "from the tap", true],
    ["salt", "Salt, 1 g", `${b.salt} g left`, b.salt > 0],
    ["onion", "Onion, chopped", `${b.onion} left`, b.onion > 0],
    ["egg", "Egg, cracked in", `${b.egg} left`, b.egg > 0],
  ];
  return (
    <div className="pointer-events-none fixed inset-0 z-20 select-none">
      <div className="absolute inset-x-3 top-3 flex flex-wrap items-start justify-between gap-2 sm:inset-x-5 sm:top-5">
        <dl className="pointer-events-auto flex rounded border border-border bg-background py-2">
          <Fact name={`Day ${h.day}`} value={clock(h.hour)} />
          <Fact name="Coins" value={String(h.coins)} />
          <Fact name="You" value={hunger(h.food)} share={h.food} />
          <Fact name="Rosa" value={well(h.rosa)} share={h.rosa} />
        </dl>
        <Button variant="outline" size="sm" className="pointer-events-auto" onClick={onLeave}>{leaveLabel}</Button>
      </div>

      <p aria-live="polite" className="absolute inset-x-0 top-28 mx-auto w-fit max-w-[90vw] sm:top-24">
        {h.note && <span className="block rounded-sm bg-foreground px-4 py-2 text-background">{h.note}</span>}
      </p>

      {h.prompt && !h.asleep && (
        <Button className="pointer-events-auto absolute right-5 bottom-10 max-w-[56vw] whitespace-normal sm:right-auto sm:left-1/2 sm:-translate-x-1/2" onClick={() => world.act()}>
          <kbd className="rounded-sm border border-current px-1.5 font-sans text-sm leading-5 pointer-coarse:hidden">E</kbd>{h.prompt}
        </Button>
      )}
      {!c && !h.stall && !h.asleep && <Stick world={world} />}

      {h.stall && (
        <Panel title="Omar's stall" closeLabel="Step back from the stall" onClose={() => world.closeStall()}>
          <ul className="divide-y divide-border border-y border-border">
            {([["onion", "Onion"], ["egg", "Egg"], ["bun", "Sweet bun"]] as const).map(([k, name]) => (
              <li key={k} className="flex items-center justify-between gap-3 py-2.5">
                <span><span className="block font-semibold">{name}</span><span className="text-sm text-muted-foreground">{world.prices[k]} coins, you have {b[k]}</span></span>
                <Button variant="outline" size="sm" disabled={h.coins < world.prices[k]} onClick={() => world.buy(k)} aria-label={`Buy one ${name.toLowerCase()}`}>Buy</Button>
              </li>
            ))}
          </ul>
          <p className="mt-3 text-sm text-muted-foreground">{h.coins} coins in your pocket</p>
        </Panel>
      )}

      {c && (
        <Panel title="Pot on the stove" closeLabel="Step back from the stove" onClose={() => world.leaveStove()}>
          <p aria-live="polite" className="mb-3 min-h-[1.6em]">{c.status || "Empty."}</p>
          <div className="grid grid-cols-2 gap-2">
            {things.map(([k, name, left, ok]) => (
              <Button key={k} variant="outline" size="sm" disabled={!ok} className="flex-col items-start gap-0 leading-tight" onClick={() => world.addToPot(k)}>
                <span>{name}</span><span className="text-sm font-normal text-muted-foreground">{left}</span>
              </Button>
            ))}
            <Button variant="outline" size="sm" onClick={() => world.stirPot()}>Stir</Button>
          </div>
          <div role="radiogroup" aria-label="Flame" className="mt-3 grid grid-cols-4 gap-1">
            {["Off", "Low", "Middle", "High"].map((n, i) => <Button key={n} role="radio" aria-checked={c.heat === i} variant={c.heat === i ? "chosen" : "outline"} size="sm" className="px-1" onClick={() => world.heat(i)}>{n}</Button>)}
          </div>
          <div className="mt-3 flex gap-2">
            <Button size="sm" className="flex-1" disabled={!c.dish} onClick={() => world.serve()}>Ladle into a bowl</Button>
            <Button variant="outline" size="sm" onClick={() => world.emptyPot()}>Pour away</Button>
          </div>
        </Panel>
      )}

      {h.asleep && (
        <div className="night pointer-events-auto absolute inset-0 flex items-end bg-background p-6 text-foreground sm:p-16">
          <div className="max-w-xl">
            <h2 className="mb-5">You sleep.</h2>
            <dl className="mb-7 grid grid-cols-[auto_1fr] gap-x-6 gap-y-1.5">
              <dt className="text-muted-foreground">In your pocket</dt><dd>{h.coins} coins</dd>
              <dt className="text-muted-foreground">In the kitchen</dt><dd>{b.rice} g rice, {b.salt} g salt, {b.onion} {b.onion === 1 ? "onion" : "onions"}, {b.egg} {b.egg === 1 ? "egg" : "eggs"}</dd>
              <dt className="text-muted-foreground">Hours worked</dt><dd>{h.worked}</dd>
              <dt className="text-muted-foreground">Rosa had a meal</dt><dd>{h.rosaFed ? "Yes" : "No"}</dd>
            </dl>
            <div className="flex flex-wrap gap-3"><Button autoFocus onClick={() => world.wake()}>Wake up</Button><Button variant="outline" onClick={onLeave}>{leaveLabel}</Button></div>
          </div>
        </div>
      )}
    </div>
  );
}
