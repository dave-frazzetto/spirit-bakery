// Card Lab rules: CSV and effect parsing, a small turn simulator and the SCORE formula. No DOM in here, so it also runs in
// a Web Worker (the page) and in Node (checks). It is a simplified copy of features/combat/logic, not the engine: enemy
// block, shield charges, Poison, Frail and spores are left out.
(function (root) {
  "use strict";

  // ---------- CSV ----------
  function parseCSV(text) {
    const rows = [];
    let row = [], cell = "", quoted = false;
    text = text.replace(/^\uFEFF/, "");
    const first = text.split(/\r?\n/, 1)[0];
    const sep = first.includes(",") ? "," : first.includes(";") ? ";" : "\t";
    for (let i = 0; i < text.length; i++) {
      const ch = text[i];
      if (quoted) {
        if (ch === '"' && text[i + 1] === '"') { cell += '"'; i++; }
        else if (ch === '"') quoted = false;
        else cell += ch;
      } else if (ch === '"') quoted = true;
      else if (ch === sep) { row.push(cell); cell = ""; }
      else if (ch === "\n") { row.push(cell); rows.push(row); row = []; cell = ""; }
      else if (ch !== "\r") cell += ch;
    }
    if (cell !== "" || row.length) { row.push(cell); rows.push(row); }
    const header = (rows.shift() || []).map(h => h.trim());
    const cards = rows.filter(r => r.some(c => c.trim() !== ""))
      .map(r => Object.fromEntries(header.map((h, i) => [h, (r[i] || "").trim()])));
    return { header, cards };
  }

  function toCSV(header, cards) {
    const esc = v => /[",\n\r]/.test(v) ? '"' + v.replace(/"/g, '""') + '"' : v;
    return [header, ...cards.map(c => header.map(h => String(c[h] ?? "")))].map(r => r.map(esc).join(",")).join("\n") + "\n";
  }

  // ---------- effects cell ----------
  // name: [positional parameters, defaults]
  const EFFECTS = {
    damage: [["amount"], { amount: 2, max_doublings: 1 }], block: [["amount"], { amount: 2 }],
    gain_moonlight: [["amount"], { amount: 1 }], spend_moonlight: [["cost", "all"], { cost: 2 }],
    draw: [["count"], { count: 1 }], draw_per_moonlight: [["per"], { per: 2 }], gain_mana: [["amount"], { amount: 1 }],
    apply_status: [["status", "stacks"], { stacks: 1 }], add_cards: [["card", "count"], { count: 1 }],
    discount_next_card: [["amount"], { amount: 1 }], strip_shield: [["count"], { count: 1 }], cleanse: [[], {}],
    gain_shield: [["amount", "cap"], { amount: 1, cap: 0 }], halve_health: [[], {}], mirror_intent: [["extra"], { extra: 0 }],
    // New abilities, not in the game yet.
    recoil: [["amount"], { amount: 1 }], recoil_hits_all: [[], {}], lose_block: [[], {}],
    charm: [[], {}], smitten: [["amount"], { amount: 1 }],
    replay_sequence: [["count"], { count: 1 }], first_card_resolves_twice: [[], {}],
  };
  const WORDS = {
    timing: ["always", "once", "afterimage"],
    counter: ["none", "sequence_card", "living_enemy", "sequence_position", "spent", "hand_other", "moonlight", "charmed_enemy", "block", "hits_stopped"],
    when: ["sequence_at_least", "block_at_least", "spent_at_least", "intent_at_most", "intent_above", "any_charmed", "no_moonlight", "half_health", "killed"],
  };
  const COUNTER_KEYS = ["bonus_per", "multiplier", "extra_hits_per"];
  const NUMBER_KEYS = ["paid_bonus", "bonus_amount", "max_amount", "max_total", "max_extra_hits", "max_doublings", "value", "instead"];
  const FLAG_KEYS = ["if_paid", "others", "doubles_per_payment"];

  function parseEffects(text) {
    const effects = [], errors = [];
    for (const part of String(text || "").split(";").map(s => s.trim()).filter(s => s && s !== "none")) {
      const m = part.match(/^([a-z_]+)\s*(?:\((.*)\))?$/i);
      const def = m && EFFECTS[m[1]];
      if (!def) { errors.push(`Unknown ability "${part}"`); continue; }
      const e = { name: m[1], ...def[1] };
      let pos = 0;
      for (const arg of (m[2] || "").split(",").map(s => s.trim()).filter(Boolean)) {
        const eq = arg.indexOf("=");
        const key = eq >= 0 ? arg.slice(0, eq).trim() : def[0][pos++];
        const raw = eq >= 0 ? arg.slice(eq + 1).trim() : arg;
        const known = key && (def[0].includes(key) || key === "timing" || key === "when" || COUNTER_KEYS.includes(key) || NUMBER_KEYS.includes(key) || FLAG_KEYS.includes(key));
        if (!known) { errors.push(`${m[1]}: unknown setting "${arg}"`); continue; }
        if (FLAG_KEYS.includes(key) || key === "all") { e[key] = raw === "yes" || raw === "true"; continue; }
        if (key === "status" || key === "card") { e[key] = raw; continue; }
        if (key === "timing" || key === "when" || COUNTER_KEYS.includes(key)) {
          const list = WORDS[COUNTER_KEYS.includes(key) ? "counter" : key];
          if (!list.includes(raw)) errors.push(`${m[1]}: unknown ${key} "${raw}"`);
          if (raw !== "none") e[key] = raw;
          continue;
        }
        if (!/^-?\d+$/.test(raw)) { errors.push(`${m[1]}: "${raw}" is not a number`); continue; }
        e[key] = parseInt(raw, 10);
      }
      effects.push(e);
    }
    return { effects, errors };
  }

  const yes = v => v === "yes" || v === "true";
  function compile(card) {
    const { effects, errors } = parseEffects(card.effects);
    const cost = parseInt(card.cost, 10);
    if (!(cost >= 0 && cost <= 9)) errors.push(`Cost "${card.cost}" is not a number from 0 to 9`);
    return {
      id: card.id, cost: cost >= 0 ? cost : 0, effects, errors, rarity: card.rarity, archetype: card.archetype, role: card.role,
      sweep: yes(card.sweep), wildcard: yes(card.wildcard), ethereal: yes(card.ethereal), dynamic: yes(card.dynamic_cost),
      fits: yes(card.fits_anywhere), moonPhase: yes(card.moon_phase) ? (card.moon_phase_cost === "" || card.moon_phase_cost == null ? 2 : +card.moon_phase_cost) : -1,
      token: yes(card.token),
    };
  }

  // ---------- decks and fights ----------
  const rep = (id, n) => Array(n).fill(id);
  const START = [...rep("moonlight_beam", 2), ...rep("pillow_punch", 2), ...rep("dreamcatcher", 2)];
  const DECKS = {
    starter: { label: "Starter deck", cards: [...rep("moonlight_beam", 2), ...rep("pillow_punch", 4), ...rep("dreamcatcher", 4)] },
    mixed: { label: "Mixed deck", cards: [...START, ...rep("moonlight_crystal", 2), "comet_shower", "pillow_flurry", "goodnight_kiss", "lucid_glimpse", "crusty_loaf", "dream_bridge"] },
    moonburst: { label: "Moonburst deck", cards: [...START, "moonlight_crystal", ...rep("hush", 2), "channel", "heavy_eyelids", "alarm_clock", "goodnight_kiss", "rooster_call"] },
    glacier: { label: "Glacier deck", cards: [...START, ...rep("night_watch", 2), ...rep("pinfeather_pillow", 2), "blanket_fort", "dream_shield", "snow_angel", "featherfall"] },
    charm: { label: "Charm deck", cards: [...START, "moonlight_crystal", ...rep("heart_shaped_cookie", 2), ...rep("moonstruck_glance", 2), "sweet_talk", "serenade", "jealous_spark"] },
  };
  // hp and the attack of each turn in its loop, from data/enemies (second loop: the Brood Queen below half health).
  const FIGHTS = {
    crowd: { label: "Crowd", note: "four Ember Mites", enemies: [[12, [3, 2]], [12, [2, 3]], [12, [3, 2]], [12, [2, 3]]] },
    pair: { label: "Pair", note: "Shell Beetle and Puffcap, without shields", enemies: [[35, [11, 11, 3]], [14, [5, 2]]] },
    boss: { label: "Boss", note: "the Brood Queen alone", enemies: [[95, [0, 11, 3], [15, 4, 15]]] },
  };
  const HAND = 4, MANA = 3, HEALTH = 40, MAX_TURNS = 8, RECOIL_MAX = 6, NODE_LIMIT = 260;

  function rng(seed) {
    return () => { seed = (seed + 0x6D2B79F5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
  }
  function shuffle(a, rand) { for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(rand() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; }

  // What a card is credited with, in raw amounts; weights turn these into points afterwards.
  const CATS = ["damage", "recoil", "redirect", "block", "prevented", "moonlight", "spent", "draw", "mana", "other", "link"];
  const CAT = Object.fromEntries(CATS.map((c, i) => [c, i]));

  function newFight(pool, deck, fight, seed) {
    return {
      draw: shuffle(deck.slice(), rng(seed)), hand: [], disc: [], mana: 0, ml: 0, discount: 0, discountBy: -1,
      block: 0, blockBy: [], shields: [], recoil: [], recoilAll: -1, firstTwice: -1, hitsStopped: 0, hp: HEALTH, seq: [], turn: 0, seed,
      mlGain: [], mlSpent: 0, aim: 0,
      en: FIGHTS[fight].enemies.map(([hp, loop, loop2]) => ({ hp, max: hp, loop, loop2, step: 0, charm: -1, smit: [], weak: [] })),
    };
  }
  function clone(s) {
    return {
      ...s, draw: s.draw.slice(), hand: s.hand.slice(), disc: s.disc.slice(), blockBy: s.blockBy.slice(), shields: s.shields.slice(),
      recoil: s.recoil.slice(), mlGain: s.mlGain.slice(), seq: s.seq.map(e => ({ ...e })),
      en: s.en.map(e => ({ ...e, smit: e.smit.slice(), weak: e.weak.slice() })),
    };
  }
  const intent = e => e.hp <= 0 ? 0 : (e.loop2 && e.hp <= e.max / 2 ? e.loop2 : e.loop)[e.step % (e.loop2 && e.hp <= e.max / 2 ? e.loop2 : e.loop).length];

  function drawCards(s, n) {
    let got = 0;
    for (let i = 0; i < n; i++) {
      if (!s.draw.length) { if (!s.disc.length) break; s.draw = shuffle(s.disc, rng(s.seed + s.turn * 101 + s.disc.length)); s.disc = []; }
      s.hand.push(s.draw.pop()); got++;
    }
    return got;
  }

  function target(s) {
    if (s.en[s.aim] && s.en[s.aim].hp > 0) return s.aim;
    let best = -1;
    s.en.forEach((e, i) => { if (e.hp > 0 && (best < 0 || e.hp < s.en[best].hp)) best = i; });
    return best;
  }

  function whenHolds(w, value, s, ctx) {
    const e = s.en[ctx.target];
    switch (w) {
      case "sequence_at_least": return s.seq.length >= value;
      case "block_at_least": return s.block >= value;
      case "spent_at_least": return ctx.spent >= value;
      case "intent_at_most": return !!e && e.hp > 0 && intent(e) <= value;
      case "intent_above": return !e || e.hp <= 0 || intent(e) > value;
      case "any_charmed": return s.en.some(x => x.hp > 0 && x.charm >= 0);
      case "no_moonlight": return s.ml === 0;
      case "half_health": return s.hp <= HEALTH / 2;
      case "killed": return ctx.killed;
    }
    return false;
  }
  function count(c, s, entry, ctx) {
    switch (c) {
      case "sequence_card": return s.seq.length;
      case "living_enemy": return s.en.filter(e => e.hp > 0).length;
      case "sequence_position": return s.seq.indexOf(entry) + 1;
      case "spent": return ctx.spent;
      case "hand_other": return entry.others;
      case "moonlight": return s.ml;
      case "charmed_enemy": return s.en.filter(e => e.hp > 0 && e.charm >= 0).length;
      case "block": return s.block;
      case "hits_stopped": return s.hitsStopped;
    }
    return 0;
  }

  // Resolves one entry once. Returns a rough point value of the resolution, used to credit the link that caused it.
  function resolve(pool, s, entry, led, log) {
    const card = pool[entry.c], owner = entry.c;
    if (card.ethereal && entry.times > 0) return 0;
    const ctx = { target: target(s), paid: false, spent: 0, killed: false };
    const first = entry.times === 0;
    entry.times++;
    if (led) led.res[owner]++;
    let worth = 0;
    const credit = (cat, n, rate) => { if (led) led.v[owner][cat] += n; worth += n * rate; };
    for (const fx of card.effects) {
      if (fx.timing === "once" && !first) { if (fx.name === "spend_moonlight") ctx.paid = false; continue; }
      if (fx.timing === "afterimage" && first) continue;
      if (fx.name === "spend_moonlight") {
        ctx.paid = false; ctx.spent = 0; ctx.paidBefore = entry.paid;
        const charm = card.effects.find(x => x.name === "charm");
        // A payment for Charm is skipped when everyone it would charm already is.
        if (charm && charmTargets(card, charm, s, ctx).every(i => s.en[i].charm >= 0)) continue;
        const cost = fx.all ? s.ml : fx.cost;
        if (led) led.tries[owner]++;
        if (cost > 0 && s.ml >= cost) {
          s.ml -= cost; s.mlSpent += cost; ctx.paid = true; ctx.spent = cost; entry.paid++;
          if (led) led.paid[owner]++;
          credit(CAT.spent, cost, -1);
        }
        continue;
      }
      if (fx.if_paid && !ctx.paid) continue;
      const holds = fx.when ? whenHolds(fx.when, fx.value || 0, s, ctx) : true;
      if (fx.when && led) { led.condTries[owner]++; if (holds) led.cond[owner]++; }
      if (!holds && fx.instead === undefined) continue;
      const base = holds && fx.instead !== undefined ? fx.instead : fx.amount;
      const bonus = ctx.paid ? fx.paid_bonus || 0 : 0;
      const counted = fx.bonus_per ? (fx.bonus_amount || 0) * count(fx.bonus_per, s, entry, ctx) : 0;
      switch (fx.name) {
        case "damage": {
          let per = base + counted + bonus;
          if (fx.doubles_per_payment) per *= 2 ** Math.min(ctx.paidBefore || 0, fx.max_doublings ?? 1);
          if (fx.multiplier) per *= count(fx.multiplier, s, entry, ctx);
          if (fx.max_total) per = Math.min(per, fx.max_total);
          let hits = 1;
          if (fx.extra_hits_per) { const x = count(fx.extra_hits_per, s, entry, ctx); hits += fx.max_extra_hits ? Math.min(x, fx.max_extra_hits) : x; }
          for (let h = 0; h < hits; h++) {
            const list = card.sweep ? s.en.map((_, i) => i) : [target(s)];
            for (const i of list) { const d = hurt(s, i, per); if (d.killed) ctx.killed = true; credit(CAT.damage, d.dealt, 1); }
          }
          if (log) log.push(`${card.id} ${per}x${hits}`);
          break;
        }
        case "halve_health": { const e = s.en[ctx.target]; if (e && e.hp > 0) credit(CAT.damage, hurt(s, ctx.target, Math.floor(e.hp / 2)).dealt, 1); break; }
        case "mirror_intent": { const e = s.en[ctx.target]; if (e && e.hp > 0 && intent(e) > 0) credit(CAT.damage, hurt(s, ctx.target, intent(e) + (fx.extra || 0)).dealt, 1); break; }
        case "block": { const n = base + counted + bonus; s.block += n; if (n > 0) s.blockBy.push([owner, n]); worth += n * 0.7; break; }
        case "lose_block": s.block = 0; s.blockBy = []; break;
        case "gain_shield": { for (let i = 0; i < base + bonus && (!fx.cap || s.shields.length < fx.cap); i++) { s.shields.push(owner); worth += 4; } break; }
        case "recoil": { for (let i = 0; i < base + bonus && s.recoil.length < RECOIL_MAX; i++) { s.recoil.push(owner); worth += 1.5; } break; }
        case "recoil_hits_all": if (s.recoilAll < 0) { s.recoilAll = owner; } break;
        case "first_card_resolves_twice": if (s.firstTwice < 0) s.firstTwice = owner; break;
        case "gain_moonlight": { let n = base + counted + bonus; if (fx.max_amount) n = Math.min(n, fx.max_amount); s.ml += n; if (n) s.mlGain.push([owner, n]); worth += n; break; }
        case "draw": { const n = drawCards(s, fx.count + bonus); credit(CAT.draw, n, 2); break; }
        case "draw_per_moonlight": { const n = drawCards(s, Math.floor(ctx.spent / fx.per)); credit(CAT.draw, n, 2); break; }
        case "gain_mana": s.mana += base + bonus; credit(CAT.mana, base + bonus, 3); break;
        case "discount_next_card": if (first) { s.discount = fx.amount; s.discountBy = owner; } break;
        case "add_cards": { const t = pool.findIndex(c => c.id === fx.card); if (t >= 0) for (let i = 0; i < fx.count; i++) s.draw.splice(Math.floor(s.draw.length / 2), 0, t); credit(CAT.other, fx.count, 1); break; }
        case "cleanse": credit(CAT.other, 1, 1); break;
        case "strip_shield": credit(CAT.other, fx.count, 1); break;
        case "apply_status": if (fx.status === "weak") for (const i of card.sweep ? s.en.keys() : [ctx.target]) if (s.en[i] && s.en[i].hp > 0) for (let k = 0; k < fx.stacks + bonus; k++) s.en[i].weak.push(owner); break;
        case "charm": for (const i of charmTargets(card, fx, s, ctx)) if (s.en[i].charm < 0) { s.en[i].charm = owner; worth += 5; } break;
        case "smitten": { let n = base + counted + bonus; if (fx.multiplier) n *= count(fx.multiplier, s, entry, ctx); for (const e of s.en) if (e.hp > 0 && e.charm >= 0) for (let k = 0; k < n; k++) e.smit.push(owner); worth += n; break; }
        case "replay_sequence": for (let r = 0; r < fx.count; r++) for (const e of s.seq) if (e !== entry && e.times > 0) credit(CAT.link, resolve(pool, s, e, led, log), 0); break;
      }
    }
    return Math.max(0, worth);
  }
  function charmTargets(card, fx, s, ctx) {
    const living = s.en.map((e, i) => i).filter(i => s.en[i].hp > 0);
    if (fx.others) return living.filter(i => i !== ctx.target);
    return card.sweep ? living : living.filter(i => i === ctx.target);
  }
  function hurt(s, i, n) {
    const e = s.en[i];
    if (!e || e.hp <= 0 || n <= 0) return { dealt: 0, killed: false };
    const dealt = Math.min(e.hp, n);
    e.hp -= dealt;
    return { dealt, killed: e.hp <= 0 };
  }

  const liveCost = (pool, s, c) => Math.max(0, (pool[c].dynamic ? chainCost(pool, s, c) : pool[c].cost) - s.discount);
  function chainCost(pool, s, c) {
    const card = pool[c], prev = s.seq[s.seq.length - 1];
    if (card.fits) return 0;
    return card.dynamic ? (prev ? prev.chain + 1 : 1) : card.cost;
  }

  function play(pool, s, handIndex, led, log) {
    const c = s.hand[handIndex], card = pool[c], cost = liveCost(pool, s, c);
    s.hand.splice(handIndex, 1);
    const full = card.dynamic ? chainCost(pool, s, c) : card.cost;
    if (s.discount) { if (led) led.v[s.discountBy][CAT.mana] += full - cost; s.discount = 0; }
    s.mana -= cost;
    if (led) { led.plays[c]++; led.manaPaid[c] += full; }
    const prev = s.seq[s.seq.length - 1];
    let bender = -1, links = !prev;
    if (prev) {
      const p = pool[prev.c];
      if (!card.dynamic && chainCost(pool, s, c) === prev.chain + 1) links = true;
      else if (card.wildcard || card.fits || card.dynamic) { links = true; bender = c; }
      else if (p.wildcard) { links = true; bender = prev.c; }
      else if (p.moonPhase >= 0 && s.ml >= p.moonPhase) { links = true; bender = prev.c; s.ml -= p.moonPhase; s.mlSpent += p.moonPhase; if (led) led.v[prev.c][CAT.spent] += p.moonPhase; }
    }
    if (!links) { for (const e of s.seq) if (!pool[e.c].ethereal) s.disc.push(e.c); s.seq = []; }
    s.seq.push({ c, chain: chainCost(pool, s, c), times: 0, paid: 0, others: s.hand.length, bender });
    for (let i = 0; i < s.seq.length; i++) {
      const e = s.seq[i];
      let worth = resolve(pool, s, e, led, log);
      if (i === 0 && s.firstTwice >= 0) { const extra = resolve(pool, s, e, led, log); if (led) led.v[s.firstTwice][CAT.link] += extra; }
      // A replay is credited to the card just played, or to the card that bent the link rules if it only happens through it.
      if (led && i < s.seq.length - 1) { let b = c; for (let j = i + 1; j < s.seq.length; j++) if (s.seq[j].bender >= 0) { b = s.seq[j].bender; break; } led.v[b][CAT.link] += worth; }
    }
  }

  // The enemies act. Returns the damage the witch takes; credits block, shields, Recoil, Weak, Charm and Smitten.
  function enemyPhase(pool, s, led) {
    let taken = 0, stopped = 0;
    const blockGiven = s.blockBy.reduce((a, b) => a + b[1], 0);
    let blockUsed = 0;
    const add = (o, cat, n) => { if (led) led.v[o][cat] += n; };
    for (let i = 0; i < s.en.length; i++) {
      const e = s.en[i];
      if (e.hp <= 0) continue;
      const raw = intent(e);
      e.step++;
      if (raw > 0) {
        const cut = Math.floor(raw * Math.max(0, 1 - 0.1 * e.weak.length));
        for (const o of e.weak) add(o, CAT.prevented, (raw - cut) / e.weak.length);
        if (e.charm >= 0) {
          let victim = s.en.findIndex((x, j) => j !== i && x.hp > 0);
          const hit = cut + e.smit.length, alone = victim < 0;
          if (alone) victim = i;
          add(e.charm, CAT.prevented, cut);
          const dealt = hurt(s, victim, alone ? Math.floor(hit / 2) : hit).dealt;
          add(e.charm, CAT.redirect, dealt * cut / Math.max(1, hit));
          for (const o of e.smit) add(o, CAT.redirect, dealt / Math.max(1, hit));
        } else {
          let left = cut, was = false;
          if (s.shields.length) { add(s.shields.shift(), CAT.prevented, left); left = 0; was = true; }
          else if (s.block > 0) { const b = Math.min(left, s.block); s.block -= b; blockUsed += b; left -= b; was = true; }
          taken += left;
          if (was) {
            stopped++;
            for (const t of s.recoilAll >= 0 ? s.en.keys() : [i]) {
              const d = hurt(s, t, s.recoil.length).dealt;
              if (t === i) for (const o of s.recoil) add(o, CAT.recoil, d / s.recoil.length); else if (d) add(s.recoilAll, CAT.recoil, d);
            }
          }
        }
      }
      e.charm = -1; e.smit = []; e.weak = [];
    }
    if (led && blockGiven > 0) for (const [o, n] of s.blockBy) { led.v[o][CAT.block] += blockUsed * n / blockGiven; led.blockMade[o] += n; }
    if (led) {
      const made = s.mlGain.reduce((a, b) => a + b[1], 0), share = made > 0 ? Math.min(1, s.mlSpent / made) : 0;
      for (const [o, n] of s.mlGain) { led.v[o][CAT.moonlight] += n * share; led.mlMade[o] += n; }
    }
    s.hitsStopped = stopped;
    s.hp -= taken;
    return taken;
  }

  // How good the witch's turn was, for choosing a line: damage, kills, damage taken, and what stays for later turns.
  function judge(pool, s, hpBefore) {
    const e = clone(s);
    const taken = enemyPhase(pool, e, null);
    const hp = e.en.reduce((a, x) => a + x.hp, 0), dead = e.en.filter(x => x.hp <= 0).length;
    return hpBefore - hp + 3 * dead - 0.9 * taken + 3 * e.shields.length + (e.recoilAll >= 0 ? 7 : 0) + (e.firstTwice >= 0 ? 7 : 0) + 0.01 * s.block;
  }

  // Best line of plays this turn: every legal order of the hand for each sensible aim, up to a node limit.
  function bestTurn(pool, s) {
    const hpBefore = s.en.reduce((a, x) => a + x.hp, 0);
    const alive = s.en.map((_, i) => i).filter(i => s.en[i].hp > 0);
    const aims = [...new Set([alive.reduce((a, b) => s.en[b].hp < s.en[a].hp ? b : a), alive.reduce((a, b) => intent(s.en[b]) > intent(s.en[a]) ? b : a)])];
    let best = { score: -Infinity, line: [], aim: aims[0] }, nodes = 0;
    const walk = (st, line, aim) => {
      const v = judge(pool, st, hpBefore) - 0.001 * line.length;
      if (v > best.score) best = { score: v, line: line.slice(), aim };
      if (st.en.every(e => e.hp <= 0)) return;
      const seen = new Set();
      for (let h = 0; h < st.hand.length; h++) {
        if (seen.has(st.hand[h]) || liveCost(pool, st, st.hand[h]) > st.mana || nodes > NODE_LIMIT * aims.length) continue;
        seen.add(st.hand[h]); nodes++;
        const n = clone(st);
        play(pool, n, h, null, null);
        line.push(h); walk(n, line, aim); line.pop();
      }
    };
    for (const aim of aims) { const st = clone(s); st.aim = aim; walk(st, [], aim); }
    return best;
  }

  function newLedger(n) {
    const zero = () => new Float64Array(n);
    return { v: Array.from({ length: n }, () => new Float64Array(CATS.length)), res: zero(), plays: zero(), drawn: zero(), tries: zero(), paid: zero(), condTries: zero(), cond: zero(), mlMade: zero(), blockMade: zero(), manaPaid: zero(), turns: 0, maxTurn: 0 };
  }

  function startTurn(s) { s.mana = MANA; s.ml = 0; s.discount = 0; s.block = 0; s.blockBy = []; s.recoil = []; s.mlGain = []; s.mlSpent = 0; drawCards(s, HAND); }
  function endTurn(pool, s) {
    for (const e of s.seq) if (!pool[e.c].ethereal) s.disc.push(e.c);
    s.disc.push(...s.hand); s.hand = []; s.seq = []; s.turn++;
  }

  function runFights(pool, deck, fight, turns, seed) {
    const led = newLedger(pool.length);
    while (led.turns < turns) {
      const s = newFight(pool, deck, fight, seed++);
      while (s.turn < MAX_TURNS && s.hp > 0 && s.en.some(e => e.hp > 0)) {
        startTurn(s);
        const best = bestTurn(pool, s), before = s.en.reduce((a, x) => a + x.hp, 0);
        s.hand.forEach(c => led.drawn[c]++);
        s.aim = best.aim;
        for (const h of best.line) { const n = s.hand.length; play(pool, s, h, led, null); for (let i = n - 1; i < s.hand.length; i++) led.drawn[s.hand[i]]++; }
        led.maxTurn = Math.max(led.maxTurn, before - s.en.reduce((a, x) => a + x.hp, 0));
        enemyPhase(pool, s, led);
        endTurn(pool, s);
        led.turns++;
      }
    }
    return led;
  }

  // ---------- one card: simulate, then score ----------
  const homeDeck = card => DECKS[card.archetype] ? card.archetype : "mixed";

  function simulateCard(pool, id, deckName, turns) {
    const at = pool.findIndex(c => c.id === id), card = pool[at];
    const name = deckName === "auto" ? homeDeck(card) : deckName;
    const base = DECKS[name].cards.map(x => pool.findIndex(c => c.id === x)).filter(i => i >= 0);
    const had = base.filter(i => i === at).length, deck = base.slice();
    for (let i = had; i < 2; i++) deck.push(at);
    const out = { deck: name };
    for (const fight of Object.keys(FIGHTS)) {
      const led = runFights(pool, deck, fight, turns, 1000);
      const plays = led.plays[at], per = n => plays ? n / plays : 0;
      out[fight] = {
        plays, playRate: led.drawn[at] ? Math.min(1, plays / led.drawn[at]) : 0, replays: per(led.res[at]),
        paid: led.tries[at] ? led.paid[at] / led.tries[at] : null, cond: led.condTries[at] ? led.cond[at] / led.condTries[at] : null,
        mana: per(led.manaPaid[at]), mlMade: per(led.mlMade[at]), blockMade: per(led.blockMade[at]),
        v: Array.from(led.v[at], per), maxTurn: led.maxTurn,
      };
    }
    return out;
  }

  const WEIGHTS = {
    block: 0.9, prevented: 0.9, recoil: 1, redirect: 1, moonlight: 1, draw: 1.5, mana: 3, other: 1, link: 0.5,
    hand: 1, uncommon: 1, rare: 2, fair: 2, strong: 5,
  };

  // The lines of the score: [name, the weight that prices it ("" = 1 point each), amount in one play of the card].
  const raw = c => r => r.v[CAT[c]];
  const PARTS = {
    damage: ["Damage dealt", "", raw("damage")], recoil: ["Recoil damage", "recoil", raw("recoil")], redirect: ["Damage between enemies", "redirect", raw("redirect")],
    block: ["Damage blocked", "block", raw("block")], prevented: ["Damage prevented", "prevented", raw("prevented")],
    moonlight: ["Moonlight made and used", "moonlight", raw("moonlight")], draw: ["Cards drawn", "draw", raw("draw")], mana: ["Mana gained or saved", "mana", raw("mana")],
    other: ["Small effects", "other", raw("other")], link: ["Replays it causes", "link", raw("link")],
    manaCost: ["Mana cost", "mana", r => -r.mana], spent: ["Moonlight spent", "moonlight", r => -r.v[CAT.spent]],
  };
  const worth = (key, w) => PARTS[key][1] ? w[PARTS[key][1]] : 1;
  const parts = (r, w) => Object.fromEntries(Object.keys(PARTS).map(k => [k, PARTS[k][2](r) * worth(k, w)]));
  const sum = o => Object.values(o).reduce((a, b) => a + b, 0);
  const allowance = (card, w) => card.rarity === "rare" ? w.rare : card.rarity === "uncommon" ? w.uncommon : 0;

  function scoreCard(card, sim, w) {
    const by = {}, fights = Object.keys(FIGHTS);
    for (const f of fights) { const p = parts(sim[f], w); by[f] = { parts: p, net: sim[f].playRate * sum(p) - w.hand }; }
    const avg = k => fights.reduce((a, f) => a + k(f), 0) / fights.length;
    const allow = allowance(card, w), score = avg(f => by[f].net) - allow;
    const st = statics(card, w);
    const nn = k => { const xs = fights.map(f => sim[f][k]).filter(x => x !== null); return xs.length ? xs.reduce((a, b) => a + b, 0) / xs.length : null; };
    const paid = nn("paid");
    const allOrNothing = card.role === "all or nothing";
    // All-or-nothing cards are judged on their best case, as their average is low on purpose.
    const label = allOrNothing ? (st.best < 12 || (paid !== null && paid < 0.1) ? "weak" : st.best <= 40 ? "fair" : st.best <= 60 ? "strong" : "too strong")
      : score < -w.fair ? "weak" : score <= w.fair ? "fair" : score <= w.strong ? "strong" : "too strong";
    const mean = {};
    for (const k of Object.keys(by.crowd.parts)) mean[k] = avg(f => by[f].parts[k]);
    return { score, label, allow, by, mean, ...st, allOrNothing, replays: avg(f => sim[f].replays), playRate: avg(f => sim[f].playRate), paid, cond: nn("cond"), maxTurn: Math.max(...fights.map(f => sim[f].maxTurn)), deck: sim.deck };
  }

  // ---------- fixed cases: no simulation, just the numbers on the card ----------
  const GOOD = { cond: true, enemies: 3, seq: 4, pos: 3, pool: 10, block: 14, stopped: 3, hand: 3, intent: 9 };
  const MID = { cond: true, enemies: 2, seq: 3, pos: 3, pool: 6, block: 8, stopped: 2, hand: 1, intent: 6 };
  const BAD = { cond: false, enemies: 1, seq: 1, pos: 1, pool: 0, block: 0, stopped: 0, hand: 0, intent: 3 };

  function once(card, w, x, first) {
    let p = 0, paid = false, spent = 0;
    const cnt = c => ({ sequence_card: x.seq, living_enemy: x.enemies, sequence_position: x.pos, spent, hand_other: x.hand, moonlight: x.pool, charmed_enemy: x.cond ? 1 : 0, block: x.block, hits_stopped: x.stopped })[c] || 0;
    for (const fx of card.effects) {
      if (fx.timing === "once" && !first) { if (fx.name === "spend_moonlight") paid = false; continue; }
      if (fx.name === "spend_moonlight") { const cost = fx.all ? x.pool : fx.cost; paid = cost > 0 && x.pool >= cost; spent = paid ? cost : 0; x.pool -= spent; p -= spent * w.moonlight; continue; }
      if (fx.if_paid && !paid) continue;
      const negative = fx.when === "intent_above";
      const holds = fx.when ? (fx.when === "spent_at_least" ? spent >= fx.value : negative ? !x.cond : x.cond) : true;
      if (!holds && fx.instead === undefined) continue;
      const base = holds && fx.instead !== undefined ? fx.instead : fx.amount, bonus = paid ? fx.paid_bonus || 0 : 0;
      let n = base + (fx.bonus_per ? (fx.bonus_amount || 0) * cnt(fx.bonus_per) : 0) + bonus;
      if (fx.max_amount) n = Math.min(n, fx.max_amount);
      if (fx.multiplier) n *= cnt(fx.multiplier);
      if (fx.max_total) n = Math.min(n, fx.max_total);
      if (fx.doubles_per_payment && !first) n *= 2;
      switch (fx.name) {
        case "damage": { let h = 1; if (fx.extra_hits_per) h += Math.min(cnt(fx.extra_hits_per), fx.max_extra_hits || 99); p += n * h * (card.sweep ? x.enemies : 1); break; }
        case "halve_health": p += 30; break;
        case "mirror_intent": p += x.intent; break;
        case "block": p += n * w.block; break;
        case "gain_shield": p += n * x.intent * w.prevented; break;
        case "recoil": p += n * Math.max(1, x.stopped) * w.recoil; break;
        case "recoil_hits_all": p += x.cond ? 12 : 0; break;
        case "first_card_resolves_twice": p += x.cond ? 12 : 0; break;
        case "gain_moonlight": p += n * w.moonlight; break;
        case "draw": p += (fx.count + bonus) * w.draw; break;
        case "draw_per_moonlight": p += Math.floor(spent / fx.per) * w.draw; break;
        case "gain_mana": p += n * w.mana; break;
        case "discount_next_card": if (first) p += fx.amount * w.mana; break;
        case "add_cards": p += fx.count * w.other; break;
        case "cleanse": p += w.other; break;
        case "strip_shield": p += fx.count * w.other; break;
        case "apply_status": p += 0.1 * fx.stacks * x.intent * w.prevented * (card.sweep ? x.enemies : 1); break;
        case "charm": p += (fx.others ? x.enemies - 1 : card.sweep ? x.enemies : 1) * x.intent * (w.prevented + w.redirect); break;
        case "smitten": p += n * (x.cond ? (card.sweep ? x.enemies : 1) : 0) * w.redirect; break;
        case "replay_sequence": p += x.cond ? 16 * fx.count * w.link * 2 : 0; break;
      }
    }
    return p;
  }
  function statics(card, w) {
    // The Moonlight pool is shared by the replays, so a big payment happens once.
    const run = (start, n) => { const x = { ...start }; let p = 0; for (let i = 0; i < (card.ethereal ? 1 : n); i++) p += once(card, w, x, i === 0); return p - card.cost * w.mana - w.hand; };
    return { first: run(MID, 3), last: run(MID, 1), worst: run(BAD, 1), best: run(GOOD, Math.max(1, 4 - card.cost)) };
  }

  // Short "base (+paid)" texts for the table.
  function numbers(card) {
    const fmt = name => {
      let base = 0, extra = 0, word = "";
      for (const fx of card.effects) if (fx.name === name) {
        const k = fx.amount ?? 0, hits = fx.extra_hits_per ? "/hit" : "", n = fx.multiplier === "spent" ? 0 : k;
        if (fx.multiplier === "spent") word = `${fx.instead ?? k}/Moonlight`;
        else if (fx.bonus_per) word = `${k ? k + " + " : ""}${fx.bonus_amount} per ${fx.bonus_per.replace(/_/g, " ")}`;
        else if (fx.if_paid) extra += n; else { base += n; extra += (fx.paid_bonus || 0) + (fx.instead !== undefined ? fx.instead - k : 0); }
        if (hits) word = `${k}/hit`;
      }
      return word || (base || extra ? `${base}${extra ? ` (+${extra})` : ""}` : "");
    };
    const sp = card.effects.find(e => e.name === "spend_moonlight");
    return { damage: fmt("damage"), block: fmt("block"), made: fmt("gain_moonlight"), spends: sp ? (sp.all ? "all" : String(sp.cost)) : "" };
  }

  // Plays a fixed line and reports what happened (used by the checks).
  function scripted(pool, ids, enemies, mana) {
    const s = newFight(pool, [], "crowd", 1);
    s.en = enemies.map(([hp, atk]) => ({ hp, max: hp, loop: [atk], step: 0, charm: -1, smit: [], weak: [] }));
    s.mana = mana ?? MANA; s.hand = ids.map(id => pool.findIndex(c => c.id === id));
    const led = newLedger(pool.length);
    for (let i = 0; i < ids.length; i++) play(pool, s, 0, led, null);
    const mid = { block: s.block, recoil: s.recoil.length, moonlight: s.ml, hp: s.en.map(e => e.hp), sequence: s.seq.length, mana: s.mana };
    const taken = enemyPhase(pool, s, led);
    return { ...mid, taken, after: s.en.map(e => e.hp) };
  }

  // ---------- the game's cards and the design file ----------
  // Cards that exist come from the game (cards.json, made by the importer from data/cards). design.csv adds each card's
  // build and role, whole rows for cards the game does not have, and for cards it has only the cells that differ from it.
  const FLAGS = ["wildcard", "sweep", "ethereal", "moon_phase", "fits_anywhere", "dynamic_cost", "token"];
  const GAME_FIELDS = ["name", "kind", "rarity", "cost", "target", "effects", "description", "school", ...FLAGS, "moon_phase_cost", "reward"];
  const LAB_FIELDS = ["archetype", "role", "change_note"];
  const DESIGN_HEADER = ["id", "name", "archetype", "role", "kind", "rarity", "cost", "target", "effects", "card_text", "change_note", "description", "school", "wildcard", "sweep", "ethereal", "moon_phase", "moon_phase_cost", "fits_anywhere", "dynamic_cost", "token", "reward"];

  // A cell's meaning, so that two ways of writing the same thing are equal.
  function meaning(field, value) {
    value = String(value ?? "").trim();
    if (FLAGS.includes(field)) return yes(value) ? "yes" : "no";
    if (field === "reward") return value === "no" ? "no" : "yes";
    if (field === "effects") {
      const { effects, errors } = parseEffects(value);
      if (errors.length) return value;
      return JSON.stringify(effects.map(e => Object.keys(e).filter(k => !(k === "cost" && e.all) && !(e[k] === false) && !(k === "timing" && e[k] === "always")).sort().map(k => [k, e[k]])));
    }
    return value;
  }
  const changedFields = (card, game) => GAME_FIELDS.filter(f => meaning(f, card[f]) !== meaning(f, game[f]) && !(f === "moon_phase_cost" && (!yes(card.moon_phase) || card[f] === "")));

  function mergeDesign(gameRows, designRows) {
    const design = new Map(designRows.map(r => [r.id, r])), games = {};
    // Cards without a school are enemy cards (Spore), unless the design file knows them.
    const shown = gameRows.filter(r => r.hexed !== "yes" && r.hidden !== "yes" && (r.school !== "none" || design.has(r.id)));
    const cards = shown.map(g => {
      const game = { ...g };
      for (const f of FLAGS) if (game[f] === "no") game[f] = "";
      if (!game.moon_phase) game.moon_phase_cost = "";
      games[g.id] = game;
      const d = design.get(g.id) || {}, card = Object.fromEntries(DESIGN_HEADER.map(f => [f, game[f] || ""]));
      for (const f of DESIGN_HEADER) if (d[f]) card[f] = d[f];
      for (const f of FLAGS) if (card[f] === "no") card[f] = "";
      // A proposal the game already has is no longer a proposal.
      if (!changedFields(card, game).length) { card.card_text = game.card_text; card.effects = game.effects; card.change_note = ""; }
      return card;
    });
    for (const d of designRows) if (!games[d.id] && d.name) cards.push(Object.fromEntries(DESIGN_HEADER.map(f => [f, d[f] || ""])));
    for (const c of cards) { c.archetype = c.archetype || "shared"; c.role = c.role || "filler"; }
    return { cards, games };
  }
  const statusOf = (card, games) => !games[card.id] ? "planned" : changedFields(card, games[card.id]).length ? "proposal" : "in game";

  // The design file for these cards, as if the cards in saved were already written to the game.
  function designRows(cards, games, saved = new Set()) {
    return cards.map(c => {
      const game = games[c.id], row = { id: c.id, archetype: c.archetype, role: c.role };
      if (saved.has(c.id)) return row;
      if (!game) return { ...c };
      const changed = changedFields(c, game);
      for (const f of changed) row[f] = FLAGS.includes(f) && !c[f] ? "no" : c[f];
      if (changed.length) { row.change_note = c.change_note; if (c.card_text !== game.card_text) row.card_text = c.card_text; }
      return row;
    });
  }
  // What the importer gets: only the changed cells of a card the game has (an empty cell keeps the game's value), all of a planned one.
  function importRows(cards, games) {
    return cards.filter(c => statusOf(c, games) !== "in game").map(c => {
      const game = games[c.id], row = { id: c.id };
      for (const f of game ? changedFields(c, game) : GAME_FIELDS) row[f] = FLAGS.includes(f) ? (yes(c[f]) ? "yes" : "no") : c[f] || "";
      if (!game) { row.school = row.school || "dreams"; row.effects = row.effects || "none"; }
      // The page does not show the game's stored cost of a card without Moon-phase, so turning it on always sends one.
      if (row.moon_phase === "yes") row.moon_phase_cost = c.moon_phase_cost || "2";
      return row;
    });
  }

  const api = { PARTS, worth, parseCSV, DESIGN_HEADER, GAME_FIELDS, FLAGS, mergeDesign, designRows, importRows, statusOf, changedFields, toCSV, parseEffects, compile, simulateCard, scoreCard, numbers, scripted, DECKS, FIGHTS, WEIGHTS, EFFECTS, WORDS, homeDeck };
  // In the page's Web Worker: one message in, one simulated card out.
  if (typeof WorkerGlobalScope !== "undefined" && root instanceof WorkerGlobalScope) {
    root.onmessage = ({ data: d }) => {
      try { root.postMessage({ run: d.run, id: d.id, sim: simulateCard(d.pool, d.id, d.deck, d.turns) }); }
      catch (err) { root.postMessage({ run: d.run, id: d.id, error: String(err) }); }
    };
  }
  if (typeof module !== "undefined" && module.exports) module.exports = api; else root.CardLab = api;
})(typeof self !== "undefined" ? self : globalThis);
