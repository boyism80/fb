import argparse
import hashlib
import io
import json
import math
import os
import re
import shutil
import statistics
import subprocess
import sys
import tempfile
import threading
import time
import zipfile
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BOT = ROOT / "server" / "bot"
CACHE = BOT / "cache" / "luarun"
SOURCES = ["scripts", "server/bot/src/crew", "include/fb/bot/crew", "tools/luarun"]
SUFFIXES = {".cpp", ".h", ".lua", ".bat"}
MARK = "@job "
COMPARE = {"<=": lambda a, b: a <= b, ">=": lambda a, b: a >= b, "==": lambda a, b: a == b}
TIMED = {"load", "cost"}
LOW = {"creationflags": subprocess.BELOW_NORMAL_PRIORITY_CLASS} if os.name == "nt" else {"preexec_fn": lambda: os.nice(10)}
METRICS = {
    "kills": lambda report: report["kills"],
    "hits": lambda report: sum(bot["attacked"] for bot in report["bots"].values()),
    "deaths": lambda report: sum(bot["dead"] for bot in report["bots"].values()),
}


class Broken(Exception):
    pass


class Tree:
    def __init__(self, name, path):
        self.name = name
        self.path = path
        self.runner = build(path)


def snapshot(path):
    for source in SOURCES:
        for file in (ROOT / source).rglob("*"):
            if file.suffix in SUFFIXES and file.is_file():
                target = path / file.relative_to(ROOT)
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(file, target)


def git(*args):
    ran = subprocess.run(["git", "--no-pager", *args], cwd=ROOT, capture_output=True)
    if ran.returncode != 0:
        raise Broken(ran.stderr.decode("utf-8", "replace").strip())
    return ran.stdout


def export(ref, path):
    commit = git("rev-parse", "--verify", "--end-of-options", f"{ref}^{{commit}}").decode().strip()
    packed = git("archive", "--format=zip", commit, *SOURCES)
    with zipfile.ZipFile(io.BytesIO(packed)) as archive:
        archive.extractall(path)


def digest(tree):
    tool = tree / "tools/luarun"
    script = (tool / "build.bat").read_text(encoding="utf-8")
    files = [tool / "luarun.cpp", tool / "build.bat"] + [tree / "server/bot/src/crew" / name for name in sorted(re.findall(r"crew\\(\w+\.cpp)", script))]
    summed = hashlib.sha256()
    for file in files:
        text = file.read_bytes().replace(b"\r\n", b"\n")
        summed.update(file.name.encode() + b"\0" + text)
        for header in re.findall(rb"#include <(fb/bot/crew/\w+\.h)>", text):
            included = tree / "include" / header.decode()
            if included not in files:
                files.append(included)
    return summed.hexdigest()[:16]


def build(tree):
    runner = CACHE / f"{digest(tree)}.exe"
    if runner.exists():
        return runner
    CACHE.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="luarun-") as made:
        made = Path(made)
        script = (tree / "tools/luarun/build.bat").read_text(encoding="utf-8")
        script = script.replace("%~dp0", f"{tree / 'tools' / 'luarun'}")
        script = script.replace("..\\..\\dependency", str(ROOT / "dependency"))
        script = script.replace("/Fe:luarun.exe", f'/Fe:"{made / "luarun.exe"}" /Fo:"{made}\\\\"')
        (made / "build.bat").write_text(script, encoding="utf-8")
        built = subprocess.run(["cmd", "/c", str(made / "build.bat")], capture_output=True)
        if built.returncode != 0:
            raise Broken("luarun does not build:\n" + (built.stdout + built.stderr).decode("mbcs", "replace"))
        fresh = CACHE / f"{os.getpid()}-{threading.get_ident()}.tmp"
        shutil.copyfile(made / "luarun.exe", fresh)
        os.replace(fresh, runner)
    return runner


class Pool:
    def __init__(self, cwd, scenery, limit):
        self.cwd = cwd
        self.scenery = scenery
        self.limit = limit
        self.lock = threading.Lock()
        self.active = set()
        self.closed = False

    def run(self, runner, code, *args):
        command = [str(runner), str(self.scenery / "scripts/test/job.lua"), (code / "scripts").as_posix(), (self.scenery / "scripts").as_posix()]
        with self.lock:
            if self.closed:
                raise Broken("stopped")
            process = subprocess.Popen(command + [str(arg) for arg in args], cwd=self.cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, **LOW)
            self.active.add(process)
        try:
            output, _ = process.communicate(timeout=self.limit)
        except subprocess.TimeoutExpired:
            process.kill()
            process.communicate()
            raise Broken(f"no end after {self.limit} s")
        finally:
            with self.lock:
                self.active.discard(process)
        text = output.decode("utf-8", "replace")
        for line in text.splitlines():
            if process.returncode == 0 and line.startswith(MARK):
                return json.loads(line[len(MARK):])
        raise Broken(f"exit {process.returncode & 0xFFFFFFFF:#x}: {text.strip()[-2000:]}")

    def close(self):
        with self.lock:
            self.closed = True
            for process in self.active:
                process.kill()


def dig(report, path):
    head, *rest = path.split(".")
    value = report["bots"].get(head, report.get(head))
    for part in rest:
        value = value.get(part) if isinstance(value, dict) else None
    return value if isinstance(value, (int, float)) else 0


def timed(path):
    return path.split(".")[0] in TIMED


def judge(scene, reports, alone=None):
    checks = []
    for path, sign, bound, *kind in scene["expect"]:
        read = alone if alone and timed(path) else reports
        value = sum(dig(report, path) for report in read) / len(read)
        checks.append({"path": path, "sign": sign, "bound": bound, "goal": kind == ["goal"], "value": value, "ok": COMPARE[sign](value, bound)})
    return checks


def retime(scene, reports, again):
    late = [check for check in judge(scene, reports) if timed(check["path"]) and not check["ok"]]
    alone = []
    for seed in range(scene["seed"], scene["seed"] + scene["seeds"]) if late else ():
        alone.append(again(seed))
        if all(check["sign"] == "<=" and sum(dig(report, check["path"]) for report in alone) > check["bound"] * scene["seeds"] for check in late):
            break
    return alone


def spread(values):
    return statistics.variance(values) / len(values) if len(values) > 1 else math.nan


def compare(values, others):
    change = statistics.fmean(values) - statistics.fmean(others)
    error = math.sqrt(spread(values) + spread(others))
    return change, error, abs(change) > 2 * error


def measure(values, others=None):
    if others is None:
        return f"{statistics.fmean(values):.2f}"
    change, error, clear = compare(values, others)
    return f"{statistics.fmean(others):.2f} -> {statistics.fmean(values):.2f} ({change:+.2f} ±{error:.2f}){' *' if clear else ''}"


def title(scene):
    return f"{scene['file']}:{scene['label']}" if scene["label"] else scene["file"]


def play(pool, trees, units, scenes, jobs):
    tasks = [(None, "unit", name) for name in units]
    tasks += [(tree, "scene", at, seed) for at, scene in enumerate(scenes) for seed in range(scene["seed"], scene["seed"] + scene["seeds"]) for tree in trees]
    tasks.sort(key=lambda task: 0 if task[1] == "unit" else -scenes[task[2]]["span"] * scenes[task[2]]["crew"])
    results = {}

    def one(task):
        try:
            if task[1] == "unit":
                return pool.run(trees[-1].runner, trees[-1].path, "unit", task[2])
            scene = scenes[task[2]]
            return pool.run(task[0].runner, task[0].path, "scene", scene["file"], scene["index"], task[3])
        except Broken as reason:
            return reason

    with ThreadPoolExecutor(jobs) as executor:
        waiting = {executor.submit(one, task): task for task in tasks}
        try:
            for done, future in enumerate(as_completed(waiting), 1):
                results[waiting[future]] = future.result()
                if sys.stderr.isatty():
                    print(f"\r{done}/{len(tasks)}", end="", file=sys.stderr, flush=True)
        except BaseException:
            pool.close()
            executor.shutdown(cancel_futures=True)
            raise
    if sys.stderr.isatty():
        print("\r", end="", file=sys.stderr)
    return results, one


def main():
    parser = argparse.ArgumentParser(description="Run the unit groups and scenes of the crew brain at once, or compare the scenes with an earlier commit")
    parser.add_argument("filter", nargs="?", default="", help="part of a unit group's or scene file's name, or file:label for one scene")
    parser.add_argument("--base", help="commit to compare the working tree with; units and timing are left out")
    parser.add_argument("--seeds", type=int, help="seeds of every scene instead of its own")
    parser.add_argument("--jobs", type=int, default=os.cpu_count(), help="runs at a time")
    parser.add_argument("--limit", type=int, default=600, help="seconds a run may take")
    options = parser.parse_args()
    if options.jobs < 1 or options.limit < 1 or (options.seeds is not None and options.seeds < 1):
        parser.error("jobs, limit and seeds start at 1")
    sys.stdout.reconfigure(encoding="utf-8")

    began = time.monotonic()
    with tempfile.TemporaryDirectory(prefix="scenes-") as staged:
        staged = Path(staged)
        snapshot(staged / "now")
        if options.base:
            export(options.base, staged / "base")
        trees = [Tree("base", staged / "base")] if options.base else []
        trees.append(Tree("now", staged / "now"))
        pool = Pool(BOT, staged / "now", options.limit)

        name, _, label = options.filter.partition(":")
        tests = staged / "now" / "scripts/test"
        units = [] if options.base or label else sorted(file.stem for file in (tests / "unit").glob("*.lua") if name in file.stem)
        files = sorted(file.stem for file in (tests / "scene").glob("*.lua") if (file.stem == name if label else name in file.stem))
        scenes = [scene for scene in pool.run(trees[-1].runner, trees[-1].path, "list", *files) if not label or scene["label"] == label]
        for scene in scenes:
            scene["seeds"] = options.seeds or scene["seeds"]
        if not units and not scenes:
            raise Broken(f"nothing matches {options.filter}")

        results, one = play(pool, trees, units, scenes, options.jobs)
        failed = total = goals = missed = 0
        played = time.monotonic() - began

        for unit in units:
            result = results[None, "unit", unit]
            again = False
            if isinstance(result, Broken) or result["failures"]:
                result, again = one((None, "unit", unit)), True
            if isinstance(result, Broken):
                total, failed = total + 1, failed + 1
                print(f"FAIL unit {unit}: {result}")
                continue
            total, failed = total + result["total"], failed + len(result["failures"])
            for case, why in result["failures"]:
                print(f"FAIL unit {unit}: {case}\n     {why}")
            if again and not result["failures"]:
                print(f"note unit {unit}: failed among the other runs, passed alone")

        sums = {metric: [0.0, 0.0, 0.0] for metric in METRICS}
        for at, scene in enumerate(scenes):
            sides = []
            for tree in trees:
                tasks = [(tree, "scene", at, seed) for seed in range(scene["seed"], scene["seed"] + scene["seeds"])]
                reports = [results[task] for task in tasks]
                broken = [(task[3], report) for task, report in zip(tasks, reports) if isinstance(report, Broken)]
                for seed, reason in broken:
                    print(f"FAIL {tree.name} {title(scene)} seed {seed}: {reason}")
                if broken and tree is trees[-1]:
                    total, failed = total + 1, failed + 1
                sides.append(None if broken else reports)
            if sides[-1] is None:
                continue
            if options.base:
                scene["expect"] = [rule for rule in scene["expect"] if not timed(rule[0])]
            alone = retime(scene, sides[-1], lambda seed: pool.run(trees[-1].runner, trees[-1].path, "scene", scene["file"], scene["index"], seed))
            checks = judge(scene, sides[-1], alone)
            hard = [check for check in checks if not check["goal"]]
            total, failed = total + len(hard), failed + sum(not check["ok"] for check in hard)
            goals, missed = goals + len(checks) - len(hard), missed + sum(check["goal"] and not check["ok"] for check in checks)
            state = "PASS" if all(check["ok"] for check in hard) else "FAIL"
            columns = []
            for metric, read in METRICS.items():
                values = [read(report) for report in sides[-1]]
                others = [read(report) for report in sides[0]] if options.base and sides[0] else None
                columns.append(f"{metric} {measure(values, others)}")
                if others:
                    sums[metric][0] += statistics.fmean(others)
                    sums[metric][1] += statistics.fmean(values)
                    sums[metric][2] += spread(values) + spread(others)
            print(f"{state} {title(scene):<20} x{scene['seeds']:<3} {'  '.join(columns)}")
            earlier = {check["path"]: check["ok"] for check in judge(scene, sides[0])} if options.base and sides[0] else {}
            for check in checks:
                if check["ok"] and earlier.get(check["path"], True):
                    continue
                word = "ok  " if check["ok"] else "goal" if check["goal"] else "FAIL"
                was = "" if check["path"] not in earlier else ", base ok" if earlier[check["path"]] else ", base failed too" if not check["ok"] else ", base failed"
                print(f"  {word} {check['path']:<34} {check['sign']} {check['bound']} (got {check['value']:.4g}{was})")
        if options.base:
            for metric, (before, after, error) in sums.items():
                change = after - before
                error = math.sqrt(error)
                print(f"SUM  {metric:<7} {before:.2f} -> {after:.2f} ({change:+.2f} ±{error:.2f}){' *' if abs(change) > 2 * error else ''}")
            print("±: standard error of the change, *: more than twice that")
        spent = time.monotonic() - began
        print(f"{'FAIL' if failed else 'PASS'}  {total} checks, {failed} failed, {missed} of {goals} goals missed, {spent:.1f}s, {spent - played:.1f}s of it timing alone")
        return 1 if failed else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Broken as reason:
        sys.exit(str(reason))
