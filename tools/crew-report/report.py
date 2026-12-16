import collections
import glob
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "server", "bot", "logs", "cluster")
ANSI = re.compile(r"\x1b\[[0-9;]*m")
WAITS = {"court", "muster", "gather", "meet", "split", "part", "close"}
STAMP = re.compile(r"(\d\d:\d\d:\d\d)\.\d+")


def lines(run):
    for path in sorted(glob.glob(os.path.join(ROOT, run + "-rel-*.log"))):
        with open(path, "rb") as handle:
            for raw in handle:
                yield ANSI.sub("", raw.decode("utf-8", "replace")).rstrip("\n")


def field(line, key):
    found = re.search(r"\b" + key + r"=(\S*)", line)
    return found.group(1) if found else None


def stamp(line):
    found = STAMP.search(line)
    return found.group(1) if found else "?"


def main():
    run = sys.argv[1]
    bots = collections.OrderedDict()
    idle = collections.defaultdict(list)
    idle_reason = collections.Counter()
    ended = collections.defaultdict(list)
    deaths = collections.Counter()
    errors = collections.Counter()
    error_text = collections.Counter()
    invites = []
    reckons = []
    learned = collections.defaultdict(list)
    grounds = collections.defaultdict(list)
    buyfail = 0
    passed = None

    def bot(name):
        if name not in bots:
            bots[name] = {"label": "?", "levels": [], "money": [], "mates": [], "spells": None}
        return bots[name]

    for line in lines(run):
        if "[crew:career] t=" in line or "[crew:roam] t=" in line:
            name = field(line, "bot")
            entry = bot(name)
            entry["label"] = field(line, "want") or line.split("] t=")[1].split()[1]
            level = field(line, "level")
            t = int(field(line, "t") or 0)
            if level is not None and (not entry["levels"] or entry["levels"][-1][1] != int(level)):
                entry["levels"].append((t, int(level)))
            money = field(line, "money")
            if money is not None:
                entry["money"].append((t, int(money)))
            mates = field(line, "mates")
            if mates is not None and (not entry["mates"] or entry["mates"][-1][1] != mates):
                entry["mates"].append((t, mates))
            spells = field(line, "spells")
            if spells is not None and "[crew:career]" in line:
                entry["spells"] = spells
        elif "[crew:purse]" in line:
            entry = bot(field(line, "bot"))
            entry["label"] = line.split("[crew:purse] ")[1].split()[0]
            pair = lambda key: [int(v) if v.lstrip("-").isdigit() else None for v in (field(line, key) or "nil->nil").split("->")]
            low, high = pair("level")
            if low is not None and high is not None:
                entry["levels"] = [(0, low), (1, high)] if high != low else [(0, low)]
            low, high = pair("money")
            if low is not None and high is not None:
                entry["money"] = [(0, low), (1, high)]
            entry["spells"] = "%s new=%s" % (field(line, "spells"), field(line, "learned"))
        elif "[crew:idle]" in line and "ended=" not in line:
            name = field(line, "bot")
            idle[name].append((stamp(line), field(line, "map"), field(line, "at"), field(line, "state")))
            idle_reason[field(line, "state")] += 1
        elif "[crew:idle]" in line:
            ended[field(line, "bot")].append((float(field(line, "ended").rstrip("s")), field(line, "state")))
        elif "leave=DEAD" in line:
            deaths[field(line, "bot")] += 1
        elif "attempt to" in line or "stack traceback" in line:
            errors[field(line, "bot") or "-"] += 1
            error_text[re.sub(r".*lua error message : ", "", line)[:140]] += 1
        elif "[crew:invite]" in line:
            invites.append((stamp(line), field(line, "bot"), field(line, "name"), field(line, "grouped")))
        elif "[crew:reckon]" in line:
            reckons.append((stamp(line), line.split("[crew:reckon] ")[1]))
        elif "> study/learn" in line:
            learned[field(line, "bot")].append(stamp(line))
        elif "[crew:ground]" in line:
            grounds[field(line, "bot")].append((stamp(line), field(line, "team"), field(line, "ground"), "farm=%s rate=%s commute=%s crowd=%s" % (field(line, "farm"), field(line, "rate"), field(line, "commute"), field(line, "crowd"))))
        elif "개 줘" in line and "result=failed" in line:
            buyfail += 1
        elif "PASSED" in line or "FAILED" in line and "Test:" in line:
            passed = line.split("] ")[-1]

    print("run", run, passed or "")
    print("deaths", sum(deaths.values()), "errors", sum(errors.values()), "buyfail", buyfail, "idle", sum(len(v) for v in idle.values()))
    for text, count in error_text.most_common(5):
        print("  error x%d %s" % (count, text))
    print()
    for name, entry in bots.items():
        levels = entry["levels"]
        money = entry["money"]
        start = levels[0][1] if levels else "?"
        end = levels[-1][1] if levels else "?"
        print("%s %s level %s->%s money %s->%s deaths %d errors %d idle %d learn %d" % (
            entry["label"], name, start, end, money[0][1] if money else "?", money[-1][1] if money else "?",
            deaths[name], errors[name], len(idle[name]), len(learned[name])))
        steps = " ".join("%d@%ds" % (level, t) for t, level in levels)
        print("  levels", steps)
        if money:
            low = min(value for _, value in money)
            print("  money low %d" % low)
        if entry["spells"]:
            print("  spells", entry["spells"])
        for t, mates in entry["mates"]:
            print("  mates @%ds %s" % (t, mates))
        for when, team, ground, farm in grounds[name][-6:]:
            print("  ground %s team=%s %s %s" % (when, team, ground, farm))
        for when, map_, at, state in idle[name][:8]:
            print("  idle %s map=%s at=%s state=%s" % (when, map_, at, state))
        if ended[name]:
            longest = max(ended[name])
            print("  idle longest %.0fs (%s) total %.0fs" % (longest[0], longest[1], sum(value for value, _ in ended[name])))
    print()
    print("idle by state", dict(idle_reason.most_common()))
    spans = collections.defaultdict(list)
    for name, values in ended.items():
        for seconds, state in values:
            spans[state].append((seconds, name))
    for state, values in sorted(spans.items(), key=lambda item: -sum(v for v, _ in item[1])):
        values.sort(reverse=True)
        print("  %s count=%d total=%.0fs longest=%.0fs(%s)" % (state, len(values), sum(v for v, _ in values), values[0][0], values[0][1]))
    print()
    print("flags")
    for name, entry in bots.items():
        found = []
        if deaths[name]:
            found.append("dead x%d" % deaths[name])
        if errors[name]:
            found.append("errors x%d" % errors[name])
        solo = [(v, st) for v, st in ended[name] if st.split("/")[-1] not in WAITS]
        if solo:
            found.append("idle %d (longest %.0fs %s)" % (len(solo), max(solo)[0], max(solo)[1]))
        money = entry["money"]
        if len(money) > 1 and money[-1][1] < money[0][1] and not learned[name]:
            found.append("money down %d->%d" % (money[0][1], money[-1][1]))
        if not any(m not in ("", "-") for _, m in entry["mates"]):
            found.append("never grouped")
        levels = entry["levels"]
        if len(levels) < 2:
            found.append("no level")
        if found:
            print("  %s %s: %s" % (entry["label"], name, ", ".join(found)))
    print("invites", len(invites))
    for when, who, name, grouped in invites[:20]:
        print("  %s %s -> %s grouped=%s" % (when, who, name, grouped))
    print("reckons", len(reckons))
    for when, text in reckons[:20]:
        print("  %s %s" % (when, text[:200]))


if __name__ == "__main__":
    main()
