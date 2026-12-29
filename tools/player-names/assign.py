#!/usr/bin/env python3
"""Give the 330 rostered players common Australian last names.

Half of each club's players take a name from the 100 most common last names in
Australia, half from the last names used in the most Australian shows and films.
Names are handed out in proportion to how common they are, so Smith turns up most.
The result is the same every time. Use --check to confirm data/players.json matches.
"""
import json, random, re, sys
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
PLAYERS = ROOT / "data/players.json"
SCREEN_MIN = 4   # a screen name has to appear in at least this many titles
LONGEST = 10     # the match strip shows ten letters


def share(weights, seats):
    """Largest-remainder shares, at least one seat each."""
    total = sum(weights.values())
    exact = {n: w * seats / total for n, w in weights.items()}
    got = {n: max(1, int(x)) for n, x in exact.items()}
    order = sorted(exact, key=lambda n: (int(exact[n]) - exact[n], n))
    i = 0
    while sum(got.values()) < seats:
        got[order[i % len(order)]] += 1
        i += 1
    assert sum(got.values()) == seats
    return [n for n in sorted(got) for _ in range(got[n])]


def distance(a, b):
    row = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        last, row[0] = row[0], i
        for j, y in enumerate(b, 1):
            last, row[j] = row[j], min(row[j] + 1, row[j - 1] + 1, last + (x != y))
    return row[-1]


def alike(a, b):
    """Too close to tell apart on one team, such as Clark and Clarke."""
    a, b = a.lower(), b.lower()
    return a[:4] == b[:4] or (a[0] == b[0] and distance(a, b) <= 2)


def pools():
    src = json.loads((HERE / "sources.json").read_text())
    real = dict(src["real_life"]["top_100"]["names"])
    # Government counts exist for the top 20 and rank Singh and Nguyen far higher.
    # Use them for those twenty, scaled so that Smith matches in both lists.
    official = dict(src["real_life"]["top_20_2007"]["names"])
    scale = real["Smith"] / official["Smith"]
    real.update({n: round(c * scale) for n, c in official.items()})
    tally = Counter(n for t in src["titles"].values() for n in t["surnames"])
    screen = {n: c for n, c in tally.items() if c >= SCREEN_MIN}
    return real, screen, tally, src


def assign(players):
    real, screen, _, src = pools()
    known = {tuple(x) for x in src["avoid_full_names"]}
    # Five skaters and a goalie each: three seats from either list, turn about.
    seats = {"real": [], "screen": []}
    for k, p in enumerate(players):
        seats["real" if (k + p["team_id"]) % 2 == 0 else "screen"].append(k)
    rng = random.Random(2026)
    names = [None] * len(players)
    for kind, weights in (("real", real), ("screen", screen)):
        bag = share(weights, len(seats[kind]))
        rng.shuffle(bag)
        for k, n in zip(seats[kind], bag):
            names[k] = n
    club = {}
    for k, p in enumerate(players):
        club.setdefault(p["team_id"], []).append(k)

    def trouble(k):
        n = names[k]
        bad = sum(alike(n, names[j]) for j in club[players[k]["team_id"]] if j != k)
        full = (players[k]["first_name"], n)
        twins = sum((players[j]["first_name"], names[j]) == full for j in range(len(players)) if j != k)
        return bad + (full in known) + twins

    for _ in range(200):
        worst = [k for k in range(len(players)) if trouble(k)]
        if not worst:
            return names
        for k in worst:
            pool = seats["real"] if k in seats["real"] else seats["screen"]
            for j in rng.sample(pool, len(pool)):
                before = trouble(k) + trouble(j)
                names[k], names[j] = names[j], names[k]
                if trouble(k) + trouble(j) < before:
                    break
                names[k], names[j] = names[j], names[k]
    raise SystemExit("could not keep teammates apart")


def main():
    text = PLAYERS.read_text()
    players = json.loads(text)
    names = assign(players)
    assert max(map(len, names)) <= LONGEST
    if "--check" in sys.argv:
        wrong = [p["id"] for p, n in zip(players, names) if p["last_name"] != n]
        print("player names match" if not wrong else "%d names differ" % len(wrong))
        raise SystemExit(bool(wrong))
    it = iter(names)
    new, n = re.subn(r'("last_name":\s*)"[^"]*"', lambda m: m[1] + json.dumps(next(it)), text)
    assert n == len(players)
    PLAYERS.write_text(new)
    print("%d players, %d last names" % (n, len(set(names))))


if __name__ == "__main__":
    main()
