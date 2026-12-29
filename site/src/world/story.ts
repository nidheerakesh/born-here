export type Shot = {
  id: string; title: string; text: string; side: "left" | "right";
  from: number[]; to: number[]; aim: number[]; aimTo?: number[]; hour: number; hourTo?: number; fov?: number;
  act?: "watch" | "walk" | "buy" | "stir" | "feed" | "farm" | "sit" | "hug"; x?: number; z?: number; turn?: number; follow?: boolean; rosa?: number;
  /** Seconds in the film. */
  sec: number; line: string;
};

export const CHAPTERS: Shot[] = [
  { id: "town", title: "", text: "", side: "left", from: [-15.5, 6.6, 12.5], to: [-24, 4.2, 5.5], aim: [-30.5, 2.3, -8], aimTo: [-33.5, 1.7, -8], hour: 6.9, hourTo: 7.6, sec: 5.5, line: "Morning. A small town,\nand you live in it." },
  { id: "rosa", title: "Rosa is coughing", text: "She's your mother. Yesterday she looked stronger. There's a little rice in the kitchen, a little salt, and 140 coins in your pocket.", side: "right", from: [-31.6, 1.8, -0.9], to: [-32.0, 1.62, -2.4], aim: [-34.3, 1.15, -5.6], hour: 7.6, act: "watch", sec: 6, line: "Your mother is coughing. You have\na little rice, and 140 coins." },
  { id: "walk", title: "Nobody tells you what to do", text: "No quest list. No glowing arrow. You see what's true, and you walk towards what matters to you.", side: "left", from: [-15.6, 1.9, 4.6], to: [-15.2, 1.7, 3.6], aim: [-18.4, 1.25, 0], hour: 8.6, act: "walk", x: -19, z: 0.4, turn: Math.PI / 2, follow: true, sec: 5.5, line: "Nobody tells you what to do." },
  { id: "market", title: "Three coins for an onion", text: "Omar's shelf is a real shelf. What you buy is gone from it. The clinic asks for 120 coins, and so far you still have them.", side: "right", from: [10.7, 2.1, 7.0], to: [11.7, 1.85, 8.2], aim: [14.3, 1.35, 11.4], hour: 10.4, act: "buy", sec: 5.5, line: "Three coins for an onion.\nThe clinic costs 120." },
  { id: "cook", title: "Cooking is cooking", text: "Rice, water, salt, heat. Too little water and it's plain rice. More, and it's porridge. Walk away and it burns.", side: "left", from: [-41.5, 2.15, -5.85], to: [-41.35, 2.05, -6.35], aim: [-40.98, 1.36, -7.4], hour: 12, act: "stir", fov: 38, sec: 6.5, line: "Too little water, plain rice.\nMore, and it's porridge." },
  { id: "feed", title: "One spoon at a time", text: "You carry the bowl over and feed her yourself. She gets better slowly, or she doesn't, because of what you did today.", side: "right", from: [-31.7, 1.75, -5.2], to: [-32.2, 1.68, -5.6], aim: [-34, 1.32, -6.75], hour: 13, act: "feed", rosa: 76, sec: 6.5, line: "You feed her, one spoon at a time." },
  { id: "work", title: "The rent comes anyway", text: "Dig, sell, cook, nurse. An hour of work pays an hour's wage. Spend it on buns if you like. Nobody will say a word.", side: "left", from: [52.7, 2.0, 12.6], to: [53.4, 1.7, 11.8], aim: [57.0, 1.15, 7.4], hour: 15.5, hourTo: 16.6, act: "farm", rosa: 80, sec: 5.5, line: "Work pays.\nThe rent comes anyway." },
  { id: "people", title: "People remember", text: "Neighbours eat, work, talk and get ill, whether you're there or not. Help one and they'll know you by it. Rob one and they'll know that too.", side: "right", from: [32.2, 1.9, 2.6], to: [33.4, 1.72, 3.4], aim: [36, 1.3, 6.0], hour: 18.2, hourTo: 18.7, act: "sit", rosa: 84, sec: 6, line: "People remember what you did." },
  { id: "home", title: "She gets up to meet you", text: "This was one day. Tomorrow, everything is where you left it.", side: "left", from: [-38.7, 1.75, -0.1], to: [-37.9, 1.6, -1.0], aim: [-36, 1.25, -3.1], hour: 19.4, hourTo: 19.8, act: "hug", rosa: 92, sec: 6.5, line: "And one evening,\nshe gets up to meet you." },
  { id: "night", title: "", text: "", side: "left", from: [-24.5, 3.6, 2.6], to: [-3, 19, 21], aim: [-32, 1.9, -7.5], aimTo: [-9, 1, -6], hour: 20.4, hourTo: 21.3, rosa: 92, sec: 6.5, line: "" },
];
