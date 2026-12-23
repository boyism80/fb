import argparse
import io
import json
import os
import shutil
import socket
import sys
import tempfile
import threading
import time
import urllib.error
import urllib.request
import uuid
import zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from scenes import Broken, Pool

BEAT = 2
PATIENCE = 30


class Measurer:
    def __init__(self, options, work):
        self.server = options.server.rstrip("/")
        self.runners = options.runners.resolve()
        self.slots = options.slots
        self.work = work
        self.about = {"id": uuid.uuid4().hex, "name": options.name, "host": socket.gethostname(), "slots": options.slots, "attached": options.attached}
        self.executor = ThreadPoolExecutor(options.slots)
        self.turn = threading.Condition()
        self.run = ""
        self.pool = None
        self.held = set()
        self.done = []
        self.fault = ""

    def fetch(self, path):
        with urllib.request.urlopen(self.server + path, timeout=PATIENCE) as reply:
            return reply.read()

    def sync(self):
        with self.turn:
            results = list(self.done)
            body = {**self.about, "runners": [file.stem for file in self.runners.iterdir()] if self.runners.is_dir() else [], "run": self.run,
                    "holding": sorted(self.held), "results": results, "fault": self.fault}
        request = urllib.request.Request(self.server + "/sync", json.dumps(body).encode(), {"Content-Type": "application/json"})
        with urllib.request.urlopen(request, timeout=PATIENCE) as reply:
            order = json.loads(reply.read())
        with self.turn:
            del self.done[:len(results)]
        return order

    def unpack(self, path, target):
        if target.exists():
            return
        for old in target.parent.glob("*"):
            shutil.rmtree(old, ignore_errors=True)
        fresh = target.with_suffix(".new")
        with zipfile.ZipFile(io.BytesIO(self.fetch(path))) as archive:
            archive.extractall(fresh)
        fresh.rename(target)

    def turn_to(self, order):
        if self.pool is not None:
            self.pool.close()
        with self.turn:
            self.run, self.pool, self.held, self.done = "", None, set(), []
        if not order["run"]:
            return
        data, code = self.work / "data" / order["data"], self.work / "code" / order["run"]
        self.unpack(f"/data/{order['data']}", data)
        self.unpack(f"/code/{order['run']}", code)
        self.pool = Pool(data / "server/bot", code / "now", order["limit"])
        self.run = order["run"]

    def play(self, pool, job):
        try:
            runner = next(self.runners.glob(f"{job['runner']}*"))
            result = {"id": job["id"], "report": pool.run(runner, pool.scenery.parent / job["side"], *job["args"])}
        except (Broken, OSError, StopIteration) as reason:
            result = {"id": job["id"], "error": f"{self.about['name']}: {reason or 'the runner is gone'}"}
        with self.turn:
            if pool is self.pool:
                self.held.discard(job["id"])
                self.done.append(result)
                self.turn.notify()

    def step(self):
        order = self.sync()
        if order["run"] != self.run:
            self.turn_to(order)
        with self.turn:
            self.fault = ""
            self.held.update(job["id"] for job in order["jobs"])
        for job in order["jobs"]:
            self.executor.submit(self.play, self.pool, job)
        with self.turn:
            if self.held and not self.done:
                self.turn.wait(BEAT)

    def serve(self):
        delay = 1
        while True:
            try:
                self.step()
                delay = 1
            except (OSError, ValueError, zipfile.BadZipFile) as reason:
                self.fault = str(reason)
                print(f"{reason}; again in {delay} s", flush=True)
                time.sleep(delay)
                delay = min(delay * 2, PATIENCE)

    def follow(self, stream):
        while stream.read(1):
            pass
        if self.pool is not None:
            self.pool.close()
        shutil.rmtree(self.work, ignore_errors=True)
        os._exit(0)


def main():
    parser = argparse.ArgumentParser(description="Play the scene runs a scene server hands out")
    parser.add_argument("--server", default=os.environ.get("SCENE_SERVER"), help="address of the scene server for measurers")
    parser.add_argument("--runners", type=Path, required=True, help="folder of the luarun builds, each named by the digest of its sources")
    parser.add_argument("--name", default=os.environ.get("SCENE_NAME") or socket.gethostname())
    parser.add_argument("--slots", type=int, default=int(os.environ.get("SCENE_SLOTS") or os.cpu_count()), help="runs at a time")
    parser.add_argument("--attached", action="store_true", help="end when the standard input closes")
    options = parser.parse_args()
    if not options.server or options.slots < 1:
        parser.error("a server and at least one slot are needed")

    with tempfile.TemporaryDirectory(prefix="measurer-") as work:
        work = Path(work)
        (work / "data").mkdir()
        (work / "code").mkdir()
        measurer = Measurer(options, work)
        if options.attached:
            threading.Thread(target=measurer.follow, args=(sys.stdin.buffer,), daemon=True).start()
        measurer.serve()


if __name__ == "__main__":
    main()
