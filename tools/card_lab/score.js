// Card Lab rules: CSV and effect parsing, a small turn simulator and the SCORE formula. No DOM in here, so it also runs in
// a Web Worker (the page) and in Node (checks). It is a simplified copy of features/combat/logic, not the engine: enemy
// block, shield charges, Poison, the block cut of Frail, Sleep and spores are left out. Moonlight is the reserve meter of
// PRD new-moonlight-meter: +1 after each resolution of a card up to the room left (cap 6, free plus locked), a spender
// pays once when played from FREE Moonlight and its cost stays locked while its card is in the sequence, its paid effects
// fire on every replay; a break frees the locked room and keeps the free Moonlight; the end of the turn empties the meter.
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
  // name: [positional parameters, defaults]. The player abilities of the game's importer catalog
  // (import_cards.gd -- --catalog); the enemy-only ones (heal, gain_attack_bonus, wake, spawn_enemies, attach_spores) are left out.
  const EFFECTS = {
    damage: [["amount"], { amount: 2 }], block: [["amount"], { amount: 2 }], spend_moonlight: [["cost"], { cost: 2 }],
    draw: [["count"], { count: 1 }], gain_mana: [["amount"], { amount: 1 }],
    apply_status: [["status", "stacks"], { stacks: 1 }], add_cards: [["card", "count"], { count: 1 }],
    discount_next_card: [["amount"], { amount: 1 }], strip_shield: [["count"], { count: 1 }], cleanse: [[], {}],
    gain_shield: [["amount", "cap"], { amount: 1, cap: 0 }], halve_health: [[], {}], mirror_intent: [["extra"], { extra: 0 }],
    recoil: [["amount"], { amount: 1 }], lose_block: [[], {}], tempt: [[], {}], craving: [["amount"], { amount: 1 }], use_intent: [["times_per"], {}],
    replay_sequence: [["count"], { count: 1 }], echo: [["cards"], { cards: 1 }],
  };
  const WORDS = {
    timing: ["always", "afterimage"],
    counter: ["none", "sequence_card", "sleeping_enemy", "tempted_enemy", "living_enemy", "sequence_position", "hand_other", "block", "hits_stopped"],
    when: ["sequence_at_least", "block_at_least", "any_tempted", "half_health", "killed", "intent_at_most", "intent_above"],
  };
  const COUNTER_KEYS = ["times_per", "bonus_per", "multiplier", "extra_hits_per"];
  const NUMBER_KEYS = ["paid_bonus", "paid_growth", "bonus_amount", "max_total", "max_extra_hits", "awakening_bonus", "value", "instead"];
  const FLAG_KEYS = ["if_paid", "others", "into_draw_pile"];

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
        const known = key && (def[0].includes(key) || key === "timing" || key === "when" || key === "target" || COUNTER_KEYS.includes(key) || NUMBER_KEYS.includes(key) || FLAG_KEYS.includes(key));
        if (!known) { errors.push(`${m[1]}: unknown setting "${arg}"`); continue; }
        if (FLAG_KEYS.includes(key)) { e[key] = raw === "yes" || raw === "true"; continue; }
        if (key === "status" || key === "card" || key === "target") { e[key] = raw; continue; }
        if (key === "timing" || key === "when" || COUNTER_KEYS.includes(key)) {
          const list = WORDS[COUNTER_KEYS.includes(key) ? "counter" : key];
          if (!list.includes(raw) && !(key === "when" && raw === "always")) errors.push(`${m[1]}: unknown ${key} "${raw}"`);
          if (raw !== "none" && !(key === "when" && raw === "always")) e[key] = raw;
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
    mixed: { label: "Mixed deck", cards: [...START, ...rep("pillow_shove", 2), "comet_shower", "pillow_flurry", "goodnight_kiss", "lucid_glimpse", "broom_swat", "dream_bridge"] },
    // The meter fills by chaining, so the builds bring cheap chain cards and spenders, no Moonlight makers.
    moonburst: { label: "Moonburst deck", cards: [...START, "hush", "counting_breaths", ...rep("channel", 2), "alarm_clock", "goodnight_kiss", "rooster_call", "moonfall"] },
    glacier: { label: "Glacier deck", cards: [...START, ...rep("bristle_up", 2), ...rep("pinfeather_pillow", 2), "dream_shield", "cuddle_up", "snow_angel", "featherfall"] },
    tempt: { label: "Tempt deck", cards: [...START, "puppy_eyes", ...rep("heart_shaped_cookie", 2), ...rep("moonstruck_glance", 2), "sweet_talk", "serenade", "jealous_spark"] },
  };
  // hp and the attack of each turn in its loop, from data/enemies (second loop: the Abyss Devourer below half health).
  const FIGHTS = {
    crowd: { label: "Crowd", note: "four Ember Mites", enemies: [[12, [3, 2]], [12, [2, 3]], [12, [3, 2]], [12, [2, 3]]] },
    pair: { label: "Pair", note: "Fluffy Armadillo and Walking Mushroom, without shields", enemies: [[35, [11, 11, 3]], [14, [5, 2]]] },
    boss: { label: "Boss", note: "the Abyss Devourer alone", enemies: [[95, [0, 11], [15, 4, 15]]] },
  };
  const HAND = 4, MANA = 3, HEALTH = 40, MAX_TURNS = 8, RECOIL_MAX = 6, NODE_LIMIT = 260;
  const MOONLIGHT_CAP = 6;  // CombatSettings.moonlight_cap (free plus locked), without Obi's Moonstruck star; every resolution of a card adds 1

  function rng(seed) {
    return () => { seed = (seed + 0x6D2B79F5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
  }
  function shuffle(a, rand) { for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(rand() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; }

  // What a card is credited with, in raw amounts; weights turn these into points afterwards.
  const CATS = ["damage", "recoil", "redirect", "block", "prevented", "draw", "mana", "other", "link"];
  const CAT = Object.fromEntries(CATS.map((c, i) => [c, i]));

  function newFight(pool, deck, fight, seed) {
    return {
      draw: shuffle(deck.slice(), rng(seed)), hand: [], disc: [], mana: 0, ml: 0, locked: 0, discount: 0, discountBy: -1,
      block: 0, blockBy: [], shields: [], recoil: [], hitsStopped: 0, hp: HEALTH, seq: [], turn: 0, seed, aim: 0,
      en: FIGHTS[fight].enemies.map(([hp, loop, loop2]) => ({ hp, max: hp, loop, loop2, step: 0, tempt: -1, smit: [], frail: [] })),
    };
  }
  function clone(s) {
    return {
      ...s, draw: s.draw.slice(), hand: s.hand.slice(), disc: s.disc.slice(), blockBy: s.blockBy.slice(), shields: s.shields.slice(),
      recoil: s.recoil.slice(), seq: s.seq.map(e => ({ ...e })),
      en: s.en.map(e => ({ ...e, smit: e.smit.slice(), frail: e.frail.slice() })),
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
      case "intent_at_most": return !!e && e.hp > 0 && intent(e) <= value;
      case "intent_above": return !e || e.hp <= 0 || intent(e) > value;
      case "any_tempted": return s.en.some(x => x.hp > 0 && x.tempt >= 0);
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
      case "hand_other": return entry.others;
      case "tempted_enemy": return s.en.filter(e => e.hp > 0 && e.tempt >= 0).length;
      case "block": return s.block;
      case "hits_stopped": return s.hitsStopped;
    }
    return 0;
  }

  // Resolves one entry once. Returns a rough point value of the resolution, used to credit the link that caused it.
  // depth > 0: an extra resolution caused by Channel or Full Moon (as the engine's echo_depth).
  function resolve(pool, s, entry, led, log, depth = 0) {
    const card = pool[entry.c], owner = entry.c;
    if (card.ethereal && entry.times > 0) return 0;
    const ctx = { target: target(s), paid: false, killed: false };
    const first = entry.times === 0;
    entry.times++;
    if (led) led.res[owner]++;
    let worth = 0;
    const credit = (cat, n, rate) => { if (led) led.v[owner][cat] += n; worth += n * rate; };
    for (const fx of card.effects) {
      if (fx.timing === "afterimage" && first) continue;
      // The gate was paid (or not) when the card was played; every resolution reads what happened.
      if (fx.name === "spend_moonlight") {
        if (entry.lit === undefined) {
          entry.lit = s.ml >= fx.cost;
          if (entry.lit) lock(s, entry, fx.cost);
          if (led) { led.tries[owner]++; if (entry.lit) led.paid[owner]++; }
        }
        ctx.paid = entry.lit;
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
          // paid_growth: a paid hit grows every time its card resolves (entry.times already counts this one).
          let per = base + counted + bonus + (ctx.paid ? (fx.paid_growth || 0) * (entry.times - 1) : 0);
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
        case "draw": {
          let n = (fx.count + bonus) * (fx.multiplier ? count(fx.multiplier, s, entry, ctx) : 1);
          if (fx.max_total) n = Math.min(n, fx.max_total);
          credit(CAT.draw, drawCards(s, n), 2);
          break;
        }
        case "gain_mana": s.mana += base + bonus; credit(CAT.mana, base + bonus, 3); break;
        case "discount_next_card": if (first) { s.discount = fx.amount; s.discountBy = owner; } break;
        case "add_cards": { const t = pool.findIndex(c => c.id === fx.card); if (t >= 0) for (let i = 0; i < fx.count; i++) s.draw.splice(Math.floor(s.draw.length / 2), 0, t); credit(CAT.other, fx.count, 1); break; }
        case "cleanse": credit(CAT.other, 1, 1); break;
        case "strip_shield": credit(CAT.other, fx.count, 1); break;
        case "apply_status": if (fx.status === "frail") for (const i of card.sweep ? s.en.keys() : [ctx.target]) if (s.en[i] && s.en[i].hp > 0) for (let k = 0; k < fx.stacks + bonus; k++) s.en[i].frail.push(owner); break;
        case "tempt": for (const i of temptTargets(card, fx, s, ctx)) if (s.en[i].tempt < 0) { s.en[i].tempt = owner; worth += 5; } break;
        case "craving": { let n = base + counted + bonus; if (fx.multiplier) n *= count(fx.multiplier, s, entry, ctx); for (const e of s.en) if (e.hp > 0 && e.tempt >= 0) for (let k = 0; k < n; k++) e.smit.push(owner); worth += n; break; }
        // Slumber Party: the target hits another living enemy (itself when alone) with its own full attack plus its Craving.
        case "use_intent": {
          const e = s.en[ctx.target], uses = fx.times_per ? count(fx.times_per, s, entry, ctx) : 1;
          for (let u = 0; u < uses && e && e.hp > 0 && intent(e) > 0; u++) {
            const others = s.en.map((_, i) => i).filter(i => i !== ctx.target && s.en[i].hp > 0);
            const at = others.length ? others[u % others.length] : ctx.target;
            const d = hurt(s, at, intent(e) + (e.tempt >= 0 ? e.smit.length : 0));
            if (d.killed) ctx.killed = true;
            credit(CAT.damage, d.dealt, 1);
          }
          break;
        }
        // Full Moon: the rest of the sequence resolves again. Never inside another extra resolution, so copies cannot loop.
        case "replay_sequence":
          if (depth > 0) break;
          for (let r = 0; r < fx.count; r++) for (const e of s.seq.slice()) if (e !== entry && e.times > 0 && !pool[e.c].ethereal) credit(CAT.link, resolve(pool, s, e, led, log, depth + 1), 0);
          break;
        // Channel: the card(s) before this one resolve once more (0 = all of them; not inside another extra resolution).
        case "echo": {
          if ((depth > 0 && fx.cards === 0) || depth > s.seq.length) break;
          if (depth > 0 && ctx.echoed) break;
          const at = s.seq.indexOf(entry);
          // Inside an echo a card echoes at most one earlier card, once (the engine's echoed_inside): no branching.
          const from = depth > 0 ? Math.max(0, at - 1) : fx.cards ? Math.max(0, at - fx.cards) : 0;
          if (depth > 0) ctx.echoed = true;
          for (const e of s.seq.slice(from, Math.max(0, at))) credit(CAT.link, resolve(pool, s, e, led, log, depth + 1), 0);
          break;
        }
      }
    }
    // The meter: +1 after every effect of this resolution.
    s.ml = Math.max(s.ml, Math.min(MOONLIGHT_CAP - s.locked, s.ml + 1));
    return Math.max(0, worth);
  }
  // A payment moves its cost from free to locked, on the entry that paid it (the engine's spend_moonlight).
  function lock(s, entry, n) { s.ml -= n; s.locked += n; entry.locked = (entry.locked || 0) + n; }
  function temptTargets(card, fx, s, ctx) {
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
    return card.dynamic ? (prev ? prev.chain + 1 : 0) : card.cost;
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
      else if (p.moonPhase >= 0 && s.ml >= p.moonPhase) { links = true; bender = prev.c; lock(s, prev, p.moonPhase); }
    }
    // A break frees the locked room before the card enters and keeps the free Moonlight: the card starts the new
    // sequence with its own +1, and a breaking spender pays from the kept free Moonlight.
    if (!links) { for (const e of s.seq) if (!pool[e.c].ethereal) s.disc.push(e.c); s.seq = []; s.locked = 0; }
    s.seq.push({ c, chain: chainCost(pool, s, c), times: 0, others: s.hand.length, bender });
    // A spender pays when played, from the meter as it is now, before the replay (the engine's _pay_spend_gate).
    const gate = card.effects.find(fx => fx.name === "spend_moonlight");
    if (gate) {
      const entry = s.seq[s.seq.length - 1];
      entry.lit = s.ml >= gate.cost;
      if (entry.lit) lock(s, entry, gate.cost);
      if (led) { led.tries[c]++; if (entry.lit) led.paid[c]++; }
    }
    for (let i = 0; i < s.seq.length; i++) {
      const e = s.seq[i];
      const worth = resolve(pool, s, e, led, log);
      // A replay is credited to the card just played, or to the card that bent the link rules if it only happens through it.
      if (led && i < s.seq.length - 1) { let b = c; for (let j = i + 1; j < s.seq.length; j++) if (s.seq[j].bender >= 0) { b = s.seq[j].bender; break; } led.v[b][CAT.link] += worth; }
    }
  }

  // The enemies act. Returns the damage the witch takes; credits block, shields, Recoil, Frail (damage only), Tempt and Craving.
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
        const frail = Math.max(0, 1 - 0.1 * e.frail.length);
        const full = Math.floor(raw * frail);
        for (const o of e.frail) add(o, CAT.prevented, (raw - full) / e.frail.length);
        // Tempted: it hits the witch AND another enemy picked at random (itself when alone), each hit lowered by 50%;
        // Craving adds only to the hit on the enemy.
        const tempted = e.tempt >= 0;
        const cut = tempted ? Math.floor(raw * frail * 0.5) : full;
        if (tempted) {
          add(e.tempt, CAT.prevented, full - cut);
          const others = s.en.map((x, j) => j).filter(j => j !== i && s.en[j].hp > 0);
          const victim = others.length ? others[Math.floor(rng(s.seed + s.turn * 37 + i)() * others.length)] : i;
          const hit = Math.floor((raw + e.smit.length) * frail * 0.5);
          const dealt = hurt(s, victim, hit).dealt;
          const own = Math.floor(raw * frail * 0.5);
          add(e.tempt, CAT.redirect, dealt * own / Math.max(1, hit));
          for (const o of e.smit) add(o, CAT.redirect, (dealt - dealt * own / Math.max(1, hit)) / e.smit.length);
        }
        if (cut > 0) {
          let left = cut, was = false;
          if (s.shields.length) { add(s.shields.shift(), CAT.prevented, left); left = 0; was = true; }
          else if (s.block > 0) { const b = Math.min(left, s.block); s.block -= b; blockUsed += b; left -= b; was = true; }
          taken += left;
          if (was) {
            stopped++;
            const d = hurt(s, i, s.recoil.length).dealt;
            for (const o of s.recoil) add(o, CAT.recoil, d / s.recoil.length);
          }
        }
      }
      e.tempt = -1; e.smit = []; e.frail = [];
    }
    if (led && blockGiven > 0) for (const [o, n] of s.blockBy) { led.v[o][CAT.block] += blockUsed * n / blockGiven; led.blockMade[o] += n; }
    s.hitsStopped = stopped;
    s.hp -= taken;
    return taken;
  }

  // How good the witch's turn was, for choosing a line: damage, kills, damage taken, and what stays for later turns.
  function judge(pool, s, hpBefore) {
    const e = clone(s);
    const taken = enemyPhase(pool, e, null);
    const hp = e.en.reduce((a, x) => a + x.hp, 0), dead = e.en.filter(x => x.hp <= 0).length;
    return hpBefore - hp + 3 * dead - 0.9 * taken + 3 * e.shields.length + 0.01 * s.block;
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
    return { v: Array.from({ length: n }, () => new Float64Array(CATS.length)), res: zero(), plays: zero(), drawn: zero(), tries: zero(), paid: zero(), condTries: zero(), cond: zero(), blockMade: zero(), manaPaid: zero(), turns: 0, maxTurn: 0 };
  }

  function startTurn(s) { s.mana = MANA; s.discount = 0; s.block = 0; s.blockBy = []; s.recoil = []; drawCards(s, HAND); }
  function endTurn(pool, s) {
    for (const e of s.seq) if (!pool[e.c].ethereal) s.disc.push(e.c);
    s.disc.push(...s.hand); s.hand = []; s.seq = []; s.ml = 0; s.locked = 0; s.turn++;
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
        mana: per(led.manaPaid[at]), blockMade: per(led.blockMade[at]),
        v: Array.from(led.v[at], per), maxTurn: led.maxTurn,
      };
    }
    return out;
  }

  // ---------- SCORE: what is written on the card, times prices. No simulation. ----------
  // Every setting is a slider on the page: [label, start, min, max].
  const SETTINGS = {
    "Prices (1 damage is always 1 point)": {
      block: ["1 block", 0.8, 0, 2], mana: ["1 mana", 3, 0, 6], draw: ["1 card drawn", 1.5, 0, 5],
    },
    "Abilities": {
      wildcard: ["Wildcard", 8, 0, 15], links: ["Link ability (Moon-phase, Fits anywhere, Previous + 1)", 3, 0, 10], enemies: ["Sweep: enemies it hits", 2, 1, 4], shield: ["1 Shield", 5, 0, 12],
      recoil: ["1 Recoil or Craving", 1.5, 0, 5], tempt: ["Tempt, per enemy", 9, 0, 15], small: ["Small effect (Frail, cleanse, remove a shield, add a card)", 1, 0, 5],
    },
    "Replays": {
      cheap: ["Cheap card replays: extra times per mana below 2", 0.5, 0, 1.5], cost_replays: ["Expensive card replays: points per cheaper card before it", 1, 0, 3],
    },
    "More settings": {
      chain: ["Chance to pay: the next card links (a break keeps the Moonlight)", 0.7, 0, 1], condition: ["Chance that a condition is met", 0.5, 0, 1],
      held: ["Block you have when a card counts it", 8, 0, 25],
      hand: ["Hand slot: taken off every card", 3, 0, 6], rarity: ["Rarity: taken off per step (uncommon 1, rare 2)", 1, 0, 4],
    },
  };
  const WEIGHTS = Object.fromEntries(Object.values(SETTINGS).flatMap(g => Object.entries(g).map(([k, v]) => [k, v[1]])));
  // Assumptions too small for a slider. Each one is spelled out in the line that uses it.
  const FAIR = 2, STRONG = 5;  // labels: fair within 2 of 0, strong up to 5
  const COUNTED = 2;           // cards in the sequence, hits stopped, and anything else a card counts
  const DYNAMIC_COST = 2;      // what "previous + 1" usually comes to
  const NEXT_CARD_COST = 1;    // what a discount can save on a usual next card
  const KILL_CHANCE = 0.3;
  const HALVE_HEALTH = 20, MIRROR_ATTACK = 8, REPLAY_ALL = 10;
  const ECHO_CARD = 4;         // what one earlier card does when it resolves once more
  // A Moonlight a Moon-phase link takes from the spenders after it. Derived for the reserve meter when its cap was 10, not re-derived for 6 (locking, a
  // break keeps the free Moonlight; docs/balance/combat.md): the old 0.5 times how much more one Moonlight now moves the
  // chance to pay of the game's spend costs (the mean drop of payChance per extra Moonlight, 0.133 now against 0.077).
  const MOON_PHASE_PRICE = 0.85;
  // The meter a card sees when it is played (and pays) in a clean chain from empty with nothing locked: 1st card 0, 2nd 1,
  // 3rd 3, 4th 6, 5th the cap (6). Only shown in the line's words; the chance itself walks every chain of the turn.
  const METER = [0, 1, 3, 6, MOONLIGHT_CAP];
  // Share of turns with at least 1, 2, 3, 4, 5 cards played (combat sim, starter deck, STRONG 100/100/99/81/27% and
  // GREEDY 100/97/90/61/14%, rounded between them): a spend that needs the 5th card is rarely reached.
  const REACH = [1, 1, 0.95, 0.7, 0.2];
  // Chance to pay a spend of [cost]: every turn of up to five cards where each card after the first links (the chain
  // slider) or breaks; a link adds its place in the sequence to the meter, a break adds 1 and KEEPS the free Moonlight
  // (only the end of the turn empties the meter), up to the cap. The spender is played on the first card that sees enough,
  // if the turn reaches it (REACH). A cost above the cap is never paid. What other spenders lock first is left out: the
  // cap counts free plus locked, so two big spenders in one sequence pay less often than this says.
  const meterPaths = (cost, link, k, seen, place, chance) => {
    if (Math.min(MOONLIGHT_CAP, seen) >= cost) return chance * REACH[k];
    if (k >= REACH.length - 1) return 0;
    if (k === 0) return meterPaths(cost, link, 1, 1, 1, chance);
    return meterPaths(cost, link, k + 1, seen + place + 1, place + 1, chance * link) + meterPaths(cost, link, k + 1, seen + 1, 1, chance * (1 - link));
  };
  const payCard = cost => METER.findIndex(m => m >= cost);
  const payChance = (cost, w) => cost > MOONLIGHT_CAP ? 0 : meterPaths(cost, w.chain, 0, 0, 0, 1);
  const ORDINAL = ["1st", "2nd", "3rd", "4th", "5th", "6th"];
  const round = x => String(Math.round(x * 100) / 100).replace("-", "−");
  const percent = x => Math.round(x * 100) + "%";
  const WHEN = {
    killed: () => "if it defeats the enemy", intent_at_most: n => `if its attack is ${n} or less`, intent_above: n => `if its attack is above ${n}`, sequence_at_least: n => `with ${n}+ cards in the sequence`,
    block_at_least: n => `with ${n}+ block`, any_tempted: () => "if an enemy is Tempted", half_health: () => "at half health or less",
  };

  // The lines of the sum: {label, how, points, keys (the settings it uses)}. luck "avg" uses the chances; "best" and
  // "worst" make every payment and condition succeed or fail.
  function scoreLines(card, w, luck = "avg") {
    const lines = [], cost = card.dynamic ? DYNAMIC_COST : card.cost, times = card.ethereal ? 1 : 1 + w.cheap * Math.max(0, 2 - cost);
    const sure = { best: 1, worst: 0 }[luck];
    // One line: amount x enemies hit x price x times x chances, spelled out. "from" says where the amount comes from.
    const add = (label, amount, key, { from = "", keys = [], odds = [], hits = null, once = false } = {}) => {
      if (!amount) return;
      const t = once ? 1 : times, price = key ? w[key] : 1, how = [from || round(amount)];
      if (hits) how.push(`${round(hits.n)} enemies${hits.sweep ? " (Sweep)" : ""}`);
      if (key) how.push(`${price} each`);
      if (t !== 1) how.push(`${round(t)} times`);
      for (const o of odds) if (o.p !== 1) how.push(`${percent(o.p)} chance${o.what ? " " + o.what : ""}`);
      const points = amount * price * (hits ? hits.n : 1) * t * odds.reduce((a, o) => a * o.p, 1);
      lines.push({ label, how: how.join(" × "), points, keys: [...new Set([key, ...keys, hits && "enemies", !once && cost < 2 && !card.ethereal && "cheap"].filter(Boolean))] });
    };
    const sweep = card.sweep ? { n: w.enemies, sweep: true } : null;
    let pay = { p: 1 }, payKeys = [], gate = null;
    for (const [at, fx] of card.effects.entries()) {
      // The meter costs nothing: a spend is bought once, when played, and the paid effects then count on every replay.
      if (fx.name === "spend_moonlight") {
        gate = fx;
        pay = { p: sure ?? payChance(fx.cost, w), what: "to pay" };
        payKeys = ["chain"];
        const n = payCard(fx.cost);
        lines.push({ label: `Spends ${fx.cost} Moonlight, once`, how: n < 0 ? "more than the meter holds: never paid" : `${percent(pay.p)} chance to pay` + (n > 0 && sure === undefined ? ` (the ${ORDINAL[n]} card of a clean chain sees ${METER[n]}, a break keeps the free Moonlight; ${percent(w.chain)} per link)` : ""), points: 0, keys: payKeys });
        continue;
      }
      // A condition: its words, its chance, and the slider that sets it.
      let cond = null, condKeys = [];
      if (fx.when) {
        const own = { killed: KILL_CHANCE }[fx.when];
        cond = { p: sure !== undefined ? (fx.when === "intent_above" ? 1 - sure : sure) : own ?? w.condition };
        condKeys = fx.when === "killed" ? [] : ["condition"];
      }
      const words = fx.when ? (WHEN[fx.when] || (() => "if the condition is met"))(fx.value) : "";
      const base = { once: fx.when === "killed", odds: fx.if_paid ? [pay] : [], keys: fx.if_paid ? payKeys : [] };
      const name = (label, ...more) => [label, ...more, fx.if_paid && gate ? "if paid" : ""].filter(Boolean).join(", ");
      // What an amount is counted by: [how many, in words, its slider].
      const of = c => ({ living_enemy: [w.enemies, "enemies", "enemies"], block: [w.held, "block", "held"] })[c] || [COUNTED, "counted", ""];
      const unit = fx.amount ?? fx.count ?? fx.stacks ?? 1, keys = [];
      let amount = unit, from = round(unit), multiply = 1;
      if (fx.bonus_per) { const [n, what, k] = of(fx.bonus_per); amount += (fx.bonus_amount || 0) * n; from = `${unit ? `(${round(unit)} + ` : ""}${fx.bonus_amount || 0} × ${round(n)} ${what}${unit ? ")" : ""}`; keys.push(k); }
      if (fx.max_amount && amount > fx.max_amount) { amount = fx.max_amount; from = `${round(amount)} (the maximum)`; }
      if (fx.multiplier) { const [n, what, k] = of(fx.multiplier); multiply = n; from += ` × ${round(n)} ${what}`; keys.push(k); }
      if (fx.extra_hits_per) { const [n, , k] = of(fx.extra_hits_per); multiply = 1 + Math.min(n, fx.max_extra_hits || 99); from += ` × ${round(multiply)} hits`; keys.push(k); }
      const cap = x => fx.max_total ? Math.min(x, fx.max_total) : x, plain = cap(amount * multiply);
      if (plain < amount * multiply) from = `${round(plain)} (the maximum)`;
      const put = (label, key, more = {}) => {
        const opts = { ...base, hits: null, ...more, keys: [...base.keys, ...keys, ...(more.keys || [])], odds: [...base.odds, ...(more.odds || [])] };
        const when = { ...opts, keys: [...opts.keys, ...condKeys], odds: [...opts.odds, cond] };
        if (fx.when && fx.instead === undefined) add(name(label, words), plain, key, { ...when, from });
        else {
          add(name(label), plain, key, { ...opts, from });
          // "Instead" is the plain amount, plus the difference when the condition holds.
          if (fx.when) { const n = multiply, full = cap(fx.instead * n); add(name(label, "more " + words), full - plain, key, { ...when, from: `(${round(full)} − ${round(plain)})` }); }
          if (fx.paid_bonus) add(`${label}, more if paid`, fx.paid_bonus * multiply, key, { ...opts, keys: [...opts.keys, ...payKeys], odds: [...opts.odds, pay], from: multiply === 1 ? "" : `${fx.paid_bonus} × ${round(multiply)}` });
          // It resolves `times` times and grows after each: on average (times - 1) / 2 steps.
          if (fx.paid_growth && times > 1) add(`${label}, growing if paid`, fx.paid_growth * (times - 1) / 2 * multiply, key, { ...opts, keys: [...opts.keys, ...payKeys], odds: [...opts.odds, pay], from: `${fx.paid_growth} × ${round((times - 1) / 2 * multiply)}` });
        }
      };
      const tempts = card.effects.slice(0, at).some(e => e.name === "tempt");
      switch (fx.name) {
        case "damage": put("Damage", "", { hits: sweep }); break;
        case "block": put("Block", "block"); break;
        case "gain_mana": put("Mana", "mana"); break;
        case "discount_next_card": add(name("Next card costs less"), Math.min(unit, NEXT_CARD_COST), "mana", { ...base, once: true, from: `${NEXT_CARD_COST} (what a usual next card costs)` }); break;
        case "draw": put("Cards drawn", "draw"); break;
        case "gain_shield": put("Shield", "shield"); break;
        case "recoil": put("Recoil", "recoil"); break;
        // Craving needs a Tempted enemy, unless this card tempts first.
        case "craving": put(tempts ? "Craving" : "Craving, if an enemy is Tempted", "recoil", { hits: sweep, ...(tempts ? {} : { odds: [{ p: sure ?? w.condition }], keys: ["condition"] }) }); break;
        // An enemy is Tempted once, however often the card is replayed.
        case "tempt": add(name("Tempt", words), fx.others ? Math.max(0, w.enemies - 1) : 1, "tempt", { ...base, once: true, hits: fx.others ? null : sweep, from: fx.others ? `${round(Math.max(0, w.enemies - 1))} (enemies besides the target)` : "", odds: [...base.odds, ...(cond ? [cond] : [])], keys: [...base.keys, ...condKeys, ...(fx.others ? ["enemies"] : [])] }); break;
        case "halve_health": add(name("Halves the enemy's health"), HALVE_HEALTH, "", { ...base, once: true, from: `about ${HALVE_HEALTH}` }); break;
        case "mirror_intent": add(name("Enemy hit by its own attack"), MIRROR_ATTACK + (fx.extra || 0), "", { ...base, from: `about ${MIRROR_ATTACK + (fx.extra || 0)}` }); break;
        case "use_intent": { const n = fx.times_per ? of(fx.times_per)[0] : 1; add(name("Enemy attacks another enemy"), MIRROR_ATTACK * n, "", { ...base, from: `${n === 1 ? "" : `${round(n)} (counted) × `}about ${MIRROR_ATTACK}` }); break; }
        case "replay_sequence": add(name("Replays the sequence"), REPLAY_ALL * fx.count, "", { ...base, from: `about ${REPLAY_ALL * fx.count}` }); break;
        case "echo": { const n = fx.cards || COUNTED; add(name(fx.cards === 1 ? "The previous card resolves again" : "Earlier cards resolve again"), ECHO_CARD * n, "", { ...base, from: `${fx.cards ? n : `${COUNTED} (counted)`} × about ${ECHO_CARD}` }); break; }
        case "lose_block": add(name("Loses your block"), -w.held, "block", { ...base, keys: [...base.keys, "held"] }); break;
        case "apply_status": put(fx.status ? fx.status[0].toUpperCase() + fx.status.slice(1) : "Status", "small", { hits: sweep }); break;
        case "strip_shield": put("Enemy shields removed", "small"); break;
        case "cleanse": put("Removes your debuffs", "small", { once: true }); break;
        case "add_cards": put("Adds a card", "small"); break;
      }
    }
    const flat = (label, key, how = "") => lines.push({ label, how, points: w[key], keys: [key] });
    if (card.wildcard) flat("Wildcard", "wildcard");
    if (card.moonPhase >= 0) lines.push({ label: "Link: Moon-phase", how: card.moonPhase ? `${w.links} − ${card.moonPhase} Moonlight × ${MOON_PHASE_PRICE} (what the spenders after it lose)` : "", points: w.links - card.moonPhase * MOON_PHASE_PRICE, keys: ["links"] });
    if (card.dynamic) flat("Link: Previous + 1", "links");
    if (card.fits) flat("Link: Fits anywhere", "links");
    if (cost) {
      lines.push({ label: "Mana cost", how: `−${cost} × ${w.mana} each` + (card.dynamic ? " (a usual cost)" : ""), points: -cost * w.mana, keys: ["mana"] });
      // With 3 mana a card that costs 1 can follow a 0, a 2 can follow a 0 and a 1, and a 3 can only start a sequence.
      const before = cost * (cost + 1) / 2 <= MANA ? cost : 0;
      if (before) lines.push({ label: "Expensive card replays", how: `${before} cheaper card${before > 1 ? "s" : ""} × ${w.cost_replays} each`, points: before * w.cost_replays, keys: ["cost_replays"] });
    }
    lines.push({ label: "Hand slot", how: "", points: -w.hand, keys: ["hand"] });
    const step = { uncommon: 1, rare: 2 }[card.rarity] || 0;
    if (step) lines.push({ label: `Rarity: ${card.rarity}`, how: `−${step} × ${w.rarity}`, points: -step * w.rarity, keys: ["rarity"] });
    return lines;
  }
  const total = lines => lines.reduce((a, l) => a + l.points, 0);

  function scoreCard(card, w) {
    const lines = scoreLines(card, w), score = total(lines), seen = Math.round(score * 10) / 10;
    const label = seen < -FAIR ? "weak" : seen <= FAIR ? "fair" : seen <= STRONG ? "strong" : "too strong";
    return { score, label, lines, worst: total(scoreLines(card, w, "worst")), best: total(scoreLines(card, w, "best")) };
  }

  // The simulated fights as points per draw: a second opinion next to SCORE, never part of it. Same prices where they exist.
  function testCard(card, sim, w) {
    const fights = Object.keys(FIGHTS), g = (f, c) => sim[f].v[CAT[c]], step = { uncommon: 1, rare: 2 }[card.rarity] || 0, by = {};
    for (const f of fights) {
      const play = g(f, "damage") + g(f, "recoil") + g(f, "redirect") + (g(f, "block") + g(f, "prevented")) * w.block
        + g(f, "draw") * w.draw + (g(f, "mana") - sim[f].mana) * w.mana + g(f, "other") * w.small + g(f, "link") * 0.5;
      by[f] = sim[f].playRate * play - 1 - step * w.rarity;
    }
    const avg = k => fights.reduce((a, f) => a + k(f), 0) / fights.length;
    const some = k => { const xs = fights.map(f => sim[f][k]).filter(x => x !== null); return xs.length ? xs.reduce((a, b) => a + b, 0) / xs.length : null; };
    return { score: avg(f => by[f]), by, replays: avg(f => sim[f].replays), playRate: avg(f => sim[f].playRate), paid: some("paid"), cond: some("cond"), maxTurn: Math.max(...fights.map(f => sim[f].maxTurn)), deck: sim.deck };
  }

  // Plays a fixed line and reports what happened (used by the checks).
  function scripted(pool, ids, enemies, mana) {
    const s = newFight(pool, [], "crowd", 1);
    s.en = enemies.map(([hp, atk]) => ({ hp, max: hp, loop: [atk], step: 0, tempt: -1, smit: [], frail: [] }));
    s.mana = mana ?? MANA; s.hand = ids.map(id => pool.findIndex(c => c.id === id));
    const led = newLedger(pool.length);
    for (let i = 0; i < ids.length; i++) play(pool, s, 0, led, null);
    const mid = { block: s.block, recoil: s.recoil.length, moonlight: s.ml, hp: s.en.map(e => e.hp), sequence: s.seq.length, mana: s.mana };
    const taken = enemyPhase(pool, s, led);
    return { ...mid, taken, after: s.en.map(e => e.hp) };
  }

  // ---------- the game's cards and the design file ----------
  // Every card comes from the game (cards.json, made by the importer from data/cards), active or not. A card the page
  // creates lives only in the browser until "Save to Godot" writes it (inactive unless its Active box is ticked).
  // design.csv adds what the game cannot hold: each card's build and role.
  const FLAGS = ["wildcard", "sweep", "ethereal", "moon_phase", "fits_anywhere", "dynamic_cost", "token"];
  const GAME_FIELDS = ["name", "active", "kind", "rarity", "cost", "target", "effects", "description", "school", ...FLAGS, "moon_phase_cost", "reward"];
  const DESIGN_HEADER = ["id", "archetype", "role"];
  // Every column of a card on the page (and of a downloaded CSV): Active right after the name.
  const CARD_HEADER = ["id", "name", "active", "archetype", "role", "kind", "rarity", "cost", "target", "effects", "card_text", "description", "school", "wildcard", "sweep", "ethereal", "moon_phase", "moon_phase_cost", "fits_anywhere", "dynamic_cost", "token", "reward"];
  // yes / no columns where an empty cell means yes (as in the importer).
  const YES_WHEN_EMPTY = ["active", "reward"];

  // A cell's meaning, so that two ways of writing the same thing are equal.
  function meaning(field, value) {
    value = String(value ?? "").trim();
    if (FLAGS.includes(field)) return yes(value) ? "yes" : "no";
    if (YES_WHEN_EMPTY.includes(field)) return value === "no" || value === "false" ? "no" : "yes";
    if (field === "effects") {
      const { effects, errors } = parseEffects(value);
      if (errors.length) return value;
      return JSON.stringify(effects.map(e => Object.keys(e).filter(k => !(e[k] === false) && !(k === "timing" && e[k] === "always")).sort().map(k => [k, e[k]])));
    }
    return value;
  }
  const changedFields = (card, game) => GAME_FIELDS.filter(f => meaning(f, card[f]) !== meaning(f, game[f]) && !(f === "moon_phase_cost" && (!yes(card.moon_phase) || card[f] === "")));
  const isActive = card => meaning("active", card.active) === "yes";

  function mergeDesign(gameRows, designRows) {
    const design = new Map(designRows.map(r => [r.id, r])), games = {};
    // Cards without a school are enemy cards (Spore), unless the design file knows them.
    const shown = gameRows.filter(r => r.hexed !== "yes" && r.hidden !== "yes" && (r.school !== "none" || design.has(r.id)));
    const cards = shown.map(g => {
      const game = { ...g };
      for (const f of FLAGS) if (game[f] === "no") game[f] = "";
      if (!game.moon_phase) game.moon_phase_cost = "";
      games[g.id] = game;
      const d = design.get(g.id) || {}, card = Object.fromEntries(CARD_HEADER.map(f => [f, game[f] || ""]));
      card.archetype = d.archetype || "shared"; card.role = d.role || "filler";
      return card;
    });
    return { cards, games };
  }

  // The design file for these cards: the build and role of every card the game has, or will have once the cards in
  // saved are written.
  function designRows(cards, games, saved = new Set()) {
    return cards.filter(c => games[c.id] || saved.has(c.id)).map(c => ({ id: c.id, archetype: c.archetype, role: c.role }));
  }
  // What the importer gets: only the changed cells of a card the game has (an empty cell keeps the game's value), all of a new one.
  function importRows(cards, games) {
    return cards.filter(c => !games[c.id] || changedFields(c, games[c.id]).length).map(c => {
      const game = games[c.id], row = { id: c.id };
      for (const f of game ? changedFields(c, game) : GAME_FIELDS) row[f] = FLAGS.includes(f) ? (yes(c[f]) ? "yes" : "no") : c[f] || "";
      if (!game) { row.school = row.school || "dreams"; row.effects = row.effects || "none"; }
      if ("active" in row) row.active = isActive(c) ? "yes" : "no";
      // The page does not show the game's stored cost of a card without Moon-phase, so turning it on always sends one.
      if (row.moon_phase === "yes") row.moon_phase_cost = c.moon_phase_cost || "2";
      return row;
    });
  }

  const api = { parseCSV, DESIGN_HEADER, CARD_HEADER, GAME_FIELDS, FLAGS, mergeDesign, designRows, importRows, isActive, changedFields, toCSV, parseEffects, compile, simulateCard, scoreCard, testCard, SETTINGS, scripted, DECKS, FIGHTS, WEIGHTS, EFFECTS, WORDS, homeDeck };
  // In the page's Web Worker: one message in, one simulated card out.
  if (typeof WorkerGlobalScope !== "undefined" && root instanceof WorkerGlobalScope) {
    root.onmessage = ({ data: d }) => {
      try { root.postMessage({ run: d.run, id: d.id, sim: simulateCard(d.pool, d.id, d.deck, d.turns) }); }
      catch (err) { root.postMessage({ run: d.run, id: d.id, error: String(err) }); }
    };
  }
  if (typeof module !== "undefined" && module.exports) module.exports = api; else root.CardLab = api;
})(typeof self !== "undefined" ? self : globalThis);
