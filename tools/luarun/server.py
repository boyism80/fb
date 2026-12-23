import argparse
import hashlib
import io
import ipaddress
import json
import os
import statistics
import subprocess
import sys
import tempfile
import threading
import time
import zipfile
from collections import deque
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

from scenes import BOT, CACHE, METRICS, ROOT, Broken, Pool, build, compare, digest, export, git, judge, snapshot, spread, timed, title

HISTORY = BOT / "logs" / "scenes"
HOLD = 10
LOST = 30
LIMIT = 600
COMMITS = 20
LIVE = {"building", "running"}


def pack(files):
    packed = io.BytesIO()
    with zipfile.ZipFile(packed, "w", zipfile.ZIP_DEFLATED, compresslevel=1) as archive:
        for name, file in files:
            archive.write(file, name)
    return packed.getvalue()


def tree_files(folder):
    return [(file.relative_to(folder).as_posix(), file) for file in sorted(folder.rglob("*")) if file.is_file()]


def data_files(maps):
    game = ROOT / "server/game"
    files = [ROOT / "include/fb/model/model.h", game / "SObj.tbl", game / "json/string.json", game / "json/spell.json"]
    files += sorted((BOT / "json").glob("*.json")) + sorted((game / "scripts").rglob("*.lua"))
    files += [file for map_id in sorted(maps) for file in sorted((game / "maps").glob(f"{map_id:06d}.*"))]
    return [(file.relative_to(ROOT).as_posix(), file) for file in files]


class Machine:
    def __init__(self, about):
        self.name = about["name"]
        self.host = about["host"]
        self.slots = about["slots"]
        self.attached = about["attached"]
        self.runners = set()
        self.seen = time.monotonic()
        self.held = set()
        self.played = 0
        self.fault = ""

    def lost(self):
        return time.monotonic() - self.seen > LOST


class Run:
    def __init__(self, options):
        self.id = time.strftime("%Y%m%d-%H%M%S")
        self.state = "building"
        self.error = ""
        self.options = options
        self.started = time.time()
        self.seconds = 0
        self.scenes = []
        self.sides = ["base", "now"] if options["base"] else ["now"]
        self.jobs = {}
        self.waiting = deque()
        self.results = {}
        self.data = b""
        self.data_id = ""
        self.code = b""

    def runners(self):
        return {job["runner"] for job in self.jobs.values()}

    def prepare(self):
        with tempfile.TemporaryDirectory(prefix="scenes-") as staged:
            staged = Path(staged)
            snapshot(staged / "now")
            if self.options["base"]:
                export(self.options["base"], staged / "base")
            built = {side: build(staged / side) for side in self.sides}
            files = sorted(file.stem for file in (staged / "now/scripts/test/scene").glob("*.lua"))
            listed = Pool(BOT, staged / "now", LIMIT).run(built["now"], staged / "now", "list", *files)
            chosen = set(self.options["scenes"])
            scenes = [scene for scene in listed if title(scene) in chosen]
            if not scenes:
                raise Broken("고른 장면이 작업 폴더에 없습니다. 목록을 다시 읽으세요")
            for scene in scenes:
                scene["seeds"] = self.options["seeds"] or scene["seeds"]
                scene["expect"] = [rule for rule in scene["expect"] if not timed(rule[0])]
            files = data_files({scene["map"] for scene in scenes})
            data = pack(files)
            summed = hashlib.sha256()
            for name, file in files:
                summed.update(name.encode() + b"\0" + hashlib.sha256(file.read_bytes()).digest())
            code = pack([(name, file) for name, file in tree_files(staged) if name.split("/")[1] == "scripts"])

        jobs = {}
        for at, scene in enumerate(scenes):
            for seed in range(scene["seed"], scene["seed"] + scene["seeds"]):
                for side in self.sides:
                    jobs[len(jobs)] = {"id": len(jobs), "scene": at, "seed": seed, "side": side, "runner": built[side].stem,
                                       "args": ["scene", scene["file"], scene["index"], seed]}
        order = sorted(jobs, key=lambda job: -scenes[jobs[job]["scene"]]["span"] * scenes[jobs[job]["scene"]]["crew"])
        return {"scenes": scenes, "jobs": jobs, "waiting": deque(order), "data": data, "data_id": summed.hexdigest()[:16], "code": code}

    def table(self):
        played = {}
        for job in self.jobs.values():
            result = self.results.get(job["id"])
            side = played.setdefault((job["scene"], job["side"]), ([], []))
            if result is not None:
                side["error" in result].append(result.get("report") or {"seed": job["seed"], "why": result.get("error", "")})
        rows = []
        totals = {metric: [0.0, 0.0, 0.0] for metric in METRICS}
        for at, scene in enumerate(self.scenes):
            now, broken = played.get((at, "now"), ([], []))
            base, unfit = played.get((at, "base"), ([], []))
            row = {"title": title(scene), "seeds": scene["seeds"], "now": len(now) + len(broken), "base": len(base) + len(unfit) if self.options["base"] else None,
                   "broken": [{**each, "side": "now"} for each in broken] + [{**each, "side": "base"} for each in unfit], "metrics": {}, "checks": []}
            for metric, read in METRICS.items():
                values, others = [read(report) for report in now], [read(report) for report in base]
                cell = {"now": statistics.fmean(values) if values else None, "base": statistics.fmean(others) if others else None}
                if values and others:
                    change, error, clear = compare(values, others)
                    cell.update(change=change, error=None if error != error else error, clear=clear)
                    for spot, value in enumerate((cell["base"], cell["now"], spread(values) + spread(others))):
                        totals[metric][spot] += value
                row["metrics"][metric] = cell
            earlier = {check["path"]: check["ok"] for check in judge(scene, base)} if base else {}
            if now:
                row["checks"] = [{**check, "base": earlier.get(check["path"])} for check in judge(scene, now)]
            whole = row["now"] == scene["seeds"] and row["base"] in (None, scene["seeds"])
            failed = bool(broken) or any(not check["ok"] and not check["goal"] for check in row["checks"])
            row["state"] = "failed" if whole and failed else "passed" if whole else "waiting"
            rows.append(row)
        summed = {}
        for metric, (before, after, error) in totals.items():
            error = error ** 0.5
            summed[metric] = {"base": before, "now": after, "change": after - before, "error": None if error != error else error, "clear": abs(after - before) > 2 * error}
        return rows, summed if self.options["base"] else None

    def describe(self):
        rows, totals = self.table()
        return {"id": self.id, "state": self.state, "error": self.error, "options": self.options, "started": self.started,
                "seconds": time.time() - self.started if self.state in LIVE else self.seconds, "jobs": len(self.jobs), "done": len(self.results), "rows": rows, "totals": totals}


class Server:
    def __init__(self):
        self.turn = threading.Condition()
        self.machines = {}
        self.run = None
        self.last = None
        kept = sorted(HISTORY.glob("*.json"))
        if kept:
            self.last = json.loads(kept[-1].read_text(encoding="utf-8"))

    def catalog(self):
        files = sorted(file.stem for file in (ROOT / "scripts/test/scene").glob("*.lua"))
        scenes = Pool(BOT, ROOT, LIMIT).run(build(ROOT), ROOT, "list", *files)
        commits = [line.split("\t", 1) for line in git("log", f"-{COMMITS}", "--format=%h%x09%s").decode("utf-8", "replace").splitlines()]
        return {"scenes": [{"title": title(scene), "file": scene["file"], "seeds": scene["seeds"], "span": scene["span"]} for scene in scenes],
                "commits": [{"id": commit, "subject": subject} for commit, subject in commits]}

    def start(self, asked):
        seeds = asked.get("seeds")
        scenes, skip = asked.get("scenes"), asked.get("skip") or []
        if not isinstance(scenes, list) or not scenes or not all(isinstance(name, str) for name in scenes + skip):
            raise Broken("돌릴 장면을 고르세요")
        if seeds is not None and (not isinstance(seeds, int) or not 1 <= seeds <= 1000):
            raise Broken("씨앗 수는 1에서 1000 사이여야 합니다")
        with self.turn:
            if self.run is not None and self.run.state in LIVE:
                raise Broken("이미 돌고 있는 시험이 있습니다")
            if not any(not machine.lost() and machine.name not in skip for machine in self.machines.values()):
                raise Broken("고른 머신 가운데 연결된 곳이 없습니다")
            for machine in self.machines.values():
                machine.held, machine.played = set(), 0
            self.run = run = Run({"scenes": scenes, "base": asked.get("base") or "", "seeds": seeds, "skip": skip})
        threading.Thread(target=self.prepare, args=(run,), daemon=True).start()

    def prepare(self, run):
        try:
            made = run.prepare()
        except (Broken, OSError) as reason:
            self.end(run, "failed", str(reason))
            return
        with self.turn:
            if run.state != "building":
                return
            for name, value in made.items():
                setattr(run, name, value)
            run.state = "running"
            for machine in self.machines.values():
                if machine.attached:
                    machine.runners |= run.runners()
            lacking = run.runners() - {runner for machine in self.machines.values() if not machine.lost() and machine.name not in run.options["skip"] for runner in machine.runners}
            self.turn.notify_all()
        if lacking:
            self.end(run, "failed", "고른 머신의 봇 C++가 이 코드와 다릅니다. 이 PC를 함께 고르거나 측정 이미지를 다시 배포하세요")

    def stop(self):
        with self.turn:
            run = self.run
        if run is None or run.state not in LIVE:
            raise Broken("돌고 있는 시험이 없습니다")
        self.end(run, "stopped")

    def end(self, run, state, error=""):
        with self.turn:
            if run.state not in LIVE:
                return
            run.seconds = time.time() - run.started
            run.state, run.error = state, error
            run.data = run.code = b""
            self.last = run.describe()
            self.turn.notify_all()
            HISTORY.mkdir(parents=True, exist_ok=True)
            (HISTORY / f"{run.id}.json").write_text(json.dumps(self.last, ensure_ascii=False), encoding="utf-8")

    def fits(self, machine):
        run = self.run
        return run is not None and run.state == "running" and machine.name not in run.options["skip"] and bool(machine.runners & run.runners())

    def give_back(self, jobs):
        waiting = set(self.run.waiting)
        for job in jobs:
            if job not in self.run.results and job not in waiting and not any(job in machine.held for machine in self.machines.values()):
                self.run.waiting.appendleft(job)

    def sweep(self):
        while True:
            time.sleep(1)
            with self.turn:
                for machine in self.machines.values():
                    if machine.held and machine.lost():
                        held, machine.held = machine.held, set()
                        self.give_back(held)
                        self.turn.notify_all()
                living = {machine.name for machine in self.machines.values() if not machine.lost()}
                self.machines = {key: machine for key, machine in self.machines.items() if not machine.lost() or machine.name not in living}

    def take(self, machine):
        run = self.run
        jobs = []
        for job in list(run.waiting):
            if len(machine.held) >= machine.slots:
                break
            if run.jobs[job]["runner"] in machine.runners:
                run.waiting.remove(job)
                machine.held.add(job)
                jobs.append(run.jobs[job])
        return jobs

    def sync(self, body):
        with self.turn:
            machine = self.machines.get(body["id"])
            if machine is None:
                machine = self.machines[body["id"]] = Machine(body)
            machine.seen, machine.runners, machine.fault = time.monotonic(), set(body["runners"]), body["fault"]
            run = self.run
            if run is not None and run.state == "running" and body["run"] == run.id:
                for result in body["results"]:
                    if result["id"] in run.jobs and result["id"] not in run.results:
                        run.results[result["id"]] = result
                        machine.played += 1
                        if result["id"] in run.waiting:
                            run.waiting.remove(result["id"])
                missing = machine.held - set(body["holding"])
                machine.held = {job for job in body["holding"] if job in run.jobs and job not in run.results}
                self.give_back(missing)
            elif run is not None and run.state == "running" and machine.held:
                held, machine.held = machine.held, set()
                self.give_back(held)
            finished = run is not None and run.state == "running" and len(run.results) == len(run.jobs)
        if finished:
            self.end(run, "done")

        until = time.monotonic() + HOLD
        with self.turn:
            while True:
                machine.seen = time.monotonic()
                fits = self.fits(machine)
                run = self.run if fits else None
                if fits and run.id == body["run"]:
                    jobs = self.take(machine)
                    if jobs or machine.held:
                        return {"run": run.id, "data": run.data_id, "limit": LIMIT, "jobs": jobs}
                elif fits:
                    return {"run": run.id, "data": run.data_id, "limit": LIMIT, "jobs": []}
                elif body["run"]:
                    return {"run": "", "jobs": []}
                left = until - time.monotonic()
                if left <= 0:
                    return {"run": body["run"], "data": run.data_id if run else "", "limit": LIMIT, "jobs": []}
                self.turn.wait(left)

    def file(self, path):
        with self.turn:
            run = self.run
            if run is None or run.state != "running":
                return None
            return {f"/data/{run.data_id}": run.data, f"/code/{run.id}": run.code}.get(path)

    def state(self):
        with self.turn:
            run = self.run
            wanted = run.runners() if run is not None and run.state == "running" else set()
            local = {digest(ROOT)}
            machines = []
            for machine in self.machines.values():
                state = "lost" if machine.lost() else "fault" if machine.fault else "stale" if not machine.attached and not machine.runners & (wanted or local) else "busy" if machine.held else "idle"
                machines.append({"name": machine.name, "host": machine.host, "slots": machine.slots, "state": state, "held": len(machine.held), "played": machine.played, "fault": machine.fault})
            stuck = bool(run is not None and run.state == "running" and run.waiting) and not any(not machine.lost() and self.fits(machine) for machine in self.machines.values())
            return {"machines": sorted(machines, key=lambda machine: machine["name"]), "run": run.describe() if run is not None else self.last, "stuck": stuck}


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    scene_server = None

    def log_message(self, *_):
        pass

    def reply(self, status, body, kind="application/json; charset=utf-8", headers=()):
        self.send_response(status)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        for name, value in headers:
            self.send_header(name, value)
        self.end_headers()
        self.wfile.write(body)

    def answer(self, value, status=200, headers=()):
        self.reply(status, json.dumps(value, ensure_ascii=False).encode(), headers=headers)

    def body(self):
        return json.loads(self.rfile.read(int(self.headers.get("Content-Length") or 0)) or b"{}")


class Measuring(Handler):
    allowed = []

    def admits(self):
        address = ipaddress.ip_address(self.client_address[0])
        if any(address in network for network in self.allowed):
            return True
        self.close_connection = True
        self.answer({"error": "this address is not allowed"}, 403)
        return False

    def do_GET(self):
        if not self.admits():
            return
        packed = self.scene_server.file(self.path)
        if packed is None:
            self.answer({"error": "not found"}, 404)
        else:
            self.reply(200, packed, "application/zip")

    def do_POST(self):
        if not self.admits():
            return
        if self.path != "/sync":
            self.close_connection = True
            self.answer({"error": "not found"}, 404)
            return
        self.answer(self.scene_server.sync(self.body()))


class Dashboard(Handler):
    origins = set()

    def admits(self):
        origin = self.headers.get("Origin")
        if urlsplit(f"//{self.headers.get('Host', '')}").hostname in ("127.0.0.1", "localhost") and (origin is None or origin in self.origins):
            return True
        self.close_connection = True
        self.answer({"error": "this page is not allowed"}, 403)
        return False

    def cross(self):
        origin = self.headers.get("Origin")
        return [("Access-Control-Allow-Origin", origin), ("Vary", "Origin")] if origin else []

    def do_OPTIONS(self):
        if self.admits():
            self.reply(204, b"", headers=self.cross() + [("Access-Control-Allow-Headers", "Content-Type"), ("Access-Control-Allow-Methods", "GET, POST")])

    def handle_call(self, calls):
        if not self.admits():
            return
        call = calls.get(self.path)
        if call is None:
            self.close_connection = True
            self.answer({"error": "not found"}, 404, self.cross())
            return
        try:
            self.answer(call() or {}, headers=self.cross())
        except (Broken, OSError, ValueError) as reason:
            self.answer({"error": str(reason)}, 409, self.cross())

    def do_GET(self):
        self.handle_call({"/state": self.scene_server.state, "/scenes": self.scene_server.catalog})

    def do_POST(self):
        if self.headers.get_content_type() != "application/json":
            self.close_connection = True
            self.answer({"error": "json only"}, 415, self.cross())
            return
        self.handle_call({"/start": lambda: self.scene_server.start(self.body()), "/stop": self.scene_server.stop})


def address(text):
    host, _, port = text.rpartition(":")
    return host, int(port)


def main():
    parser = argparse.ArgumentParser(description="Hand the crew scenes out to measurers and show them on the bot dashboard")
    parser.add_argument("--listen", type=address, default=("127.0.0.1", 8092), help="address of the dashboard's calls, this machine only")
    parser.add_argument("--measurers", type=address, default=("127.0.0.1", 8093), help="address for measurers")
    parser.add_argument("--allow", type=ipaddress.ip_network, action="append", default=[], help="network measurers may connect from beside this machine, repeatable")
    parser.add_argument("--dashboard", action="append", default=[], help="origin of the bot dashboard, repeatable")
    parser.add_argument("--slots", type=int, default=os.cpu_count(), help="runs at a time on this machine, 0 for none")
    options = parser.parse_args()
    if options.listen[0] not in ("127.0.0.1", "localhost"):
        parser.error("the dashboard's calls stay on this machine")

    server = Server()
    Handler.scene_server = server
    host = "127.0.0.1" if options.measurers[0] in ("0.0.0.0", "") else options.measurers[0]
    Measuring.allowed = [ipaddress.ip_network(host), *options.allow]
    Dashboard.origins = set(options.dashboard or ["http://127.0.0.1:8089", "http://localhost:8089"])
    ThreadingHTTPServer.daemon_threads = True
    ThreadingHTTPServer.allow_reuse_address = os.name != "nt"
    measuring = ThreadingHTTPServer(options.measurers, Measuring)
    dashboard = ThreadingHTTPServer(options.listen, Dashboard)
    threading.Thread(target=measuring.serve_forever, daemon=True).start()
    threading.Thread(target=server.sweep, daemon=True).start()

    local = None
    if options.slots > 0:
        build(ROOT)
        local = subprocess.Popen([sys.executable, str(Path(__file__).with_name("measurer.py")), "--server", f"http://{host}:{options.measurers[1]}", "--runners", str(CACHE),
                                  "--slots", str(options.slots), "--attached"], stdin=subprocess.PIPE)
    print(f"scene server: dashboard {options.listen[0]}:{options.listen[1]}, measurers {options.measurers[0]}:{options.measurers[1]}", flush=True)
    try:
        dashboard.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        if local is not None:
            local.stdin.close()
            local.wait()


if __name__ == "__main__":
    main()
