"""Opt-in paired measurements for the four optimized builds from probe/lab.blood."""
import hashlib
import json
import os
from pathlib import Path
import platform
import random
import resource
import shutil
import sqlite3
from statistics import median, quantiles
import subprocess
import sys
import tempfile
import time


PAIRS = 30
FILES = 32
BUILDS = ("baseline", "candidate", "extra-scan", "restored")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def spread(values):
    return quantiles(values, n=4, method="inclusive")


def interval(deltas):
    rng = random.Random(114)
    draws = sorted(median(rng.choices(deltas, k=len(deltas))) for _ in range(4000))
    return [draws[99], draws[3899]]


def check_statistics():
    require(spread([20, 1, 4, 2, 100]) == [2, 4, 20], "quartiles")
    require(interval([5] * PAIRS) == [5, 5], "constant paired difference")
    require(interval([0] * 15 + [10] * 15) == [0, 10], "bootstrap tails")
    require(not within_floor(0, [-40, 40], 10), "wide noise interval")
    require(sensitivity(10, 10, 50) == {"verdict": "inconclusive"}, "threshold tie")
    require(sensitivity(11, 10, 50) == {"verdict": "detected", "sensitivity_minimum_percent": 20},
            "detected scan")


def within_floor(delta, bounds, floor):
    return -floor < bounds[0] <= delta <= bounds[1] < floor


def sensitivity(lower, floor, clean):
    if lower <= floor:
        return {"verdict": "inconclusive"}
    return {"verdict": "detected", "sensitivity_minimum_percent": 100 * floor / clean}


def session(n):
    return f"00000000-0000-4000-8000-{n:012}"


def citation(source, n):
    parts = [source, session(n), "i0"]
    text = "".join(f"{len(p)}:{p}" for p in parts)
    return "m" + hashlib.sha256(text.encode()).hexdigest()[:16]


def invoke(program, args, home, stdin=""):
    # Keep the wrapper in both arms. CPU includes time(1); RSS is its child's peak.
    env = {"HOME": str(home), "RECALL_HOME": str(home / "index"),
           "CODEX_THREAD_ID": session(999), "LC_ALL": "C"}
    mac = sys.platform == "darwin"
    flags = ["-l"] if mac else ["-f", "%M"]
    report = home / "resources"
    report.unlink(missing_ok=True)
    command = ["/usr/bin/time", "-o", report, *flags, program, *args]
    before = resource.getrusage(resource.RUSAGE_CHILDREN)
    start = time.perf_counter_ns()
    result = subprocess.run(command, input=stdin, cwd=home, env=env,
                            text=True, capture_output=True, timeout=120)
    wall = time.perf_counter_ns() - start
    after = resource.getrusage(resource.RUSAGE_CHILDREN)
    usage = report.read_text()
    if mac:
        rss, = [int(line.split()[0]) for line in usage.splitlines()
                if "maximum resident set size" in line]
    else:
        rss = int(usage.splitlines()[-1]) * 1024
    return result, dict(exit=result.returncode, wall_ms=wall / 1e6, rss_bytes=rss,
                               cpu_ms=1000 * ((after.ru_utime - before.ru_utime)
                                              + (after.ru_stime - before.ru_stime)))


class Fixture:
    def __init__(self, home, tokens, changed, visible):
        self.home = home
        self.index = home / "index"
        self.snapshot = home / "snapshot"
        self.visible = visible
        self.changed = changed
        self.rows = 160 if visible else 8
        self.sessions = home / ".codex/sessions"
        self.sessions.mkdir(parents=True)
        for folder in ("here", "away"):
            (home / folder).mkdir()
        self.bodies = {}
        self.tokens = tokens
        self.write(FILES, "initial")

    def write(self, count, marker):
        for n in range(count):
            folder = "here" if not self.visible or n < self.visible else "away"
            meta = dict(id=session(n), cwd=str(self.home / folder), source="cli")
            path = self.sessions / f"rollout-{session(n)}.jsonl"
            with path.open("w") as out:
                print(json.dumps(dict(type="session_meta", payload=meta)), file=out)
                for i in range(self.rows):
                    body = f"{marker} item{n} row{i}" + " token" * (self.tokens - 3)
                    if self.visible and i == 0 and n in (0, FILES - 1):
                        body = "needle visible" if n == 0 else "needle sentinel"
                    self.bodies[session(n), f"i{i}"] = body
                    item = dict(type="UserMessage", id=f"i{i}", content=[dict(type="text", text=body)])
                    event = dict(type="item_completed", completed_at_ms=1767225600000 + i, item=item)
                    print(json.dumps(dict(type="event_msg", payload=event)), file=out)

    def validate_index(self, reply):
        require(reply["v"] == 1 and reply["index"] == "current" and not reply["uncovered"],
                "index status")
        source, = reply["sources"]
        require(source["provider"] == "codex" and source["complete"] and
                source["gap_count"] == 0 and not source["gaps"], "source coverage")
        db = sqlite3.connect((self.index / "index.db").as_uri() + "?mode=ro", uri=True)
        try:
            rows = db.execute("SELECT native_id, native_key, body FROM sessions s "
                              "JOIN messages m ON m.session_id=s.id").fetchall()
            require(len(rows) == len(self.bodies) and
                    {(n, key): body for n, key, body in rows} == self.bodies, "stale index")
        finally:
            db.close()
        return source["id"]

    def restore(self, binary):
        if self.index.exists():
            shutil.rmtree(self.index)
        saved = self.snapshot if binary == self.baseline else self.home / "upgraded"
        if saved.exists():
            shutil.copytree(saved, self.index)

    def prepare(self, bins):
        self.baseline = bins["baseline"]
        if self.visible or self.changed:
            self.source = self.index_once(self.baseline, FILES)
            self.index.rename(self.snapshot)
            self.restore(self.baseline)
            self.index_once(bins["candidate"], 0)
            self.index.rename(self.home / "upgraded")
        if self.changed:
            self.write(self.changed, "refreshed")
        for binary in bins.values():
            self.run(binary)
            if self.visible:
                self.search(binary, "here", "sentinel", None)
                self.search(binary, "away", "sentinel", FILES - 1)

    def search(self, binary, folder, word, expected):
        self.restore(binary)
        out, self.metrics = invoke(binary, ["search", "--workspace", str(self.home / folder)],
                                   self.home, word + "\n")
        require(out.returncode == 0 and not out.stderr, "search exit or diagnostics")
        results = [] if expected is None else [dict(
            id=citation(self.source, expected), session=session(expected), source="codex",
            index=1, date="2026-01-01T00:00:00Z", excerpt=self.bodies[session(expected), "i0"])]
        if results and binary != self.baseline:
            results[0].update(source_id=self.source, possible_mirror=False)
        require(json.loads(out.stdout) == dict(v=1, results=results), "incorrect or exposed search result")
        return self.metrics

    def index_once(self, binary, count):
        out, self.metrics = invoke(binary, ["index"], self.home)
        require(out.returncode == 0, "index exit")
        source = self.validate_index(json.loads(out.stdout))
        expected = f"{source}: {count} changed, {FILES - count} unchanged, 0 lost, 0 gaps\n"
        require(out.stderr == expected, "unexpected index operations")
        self.metrics.update(changed=count, unchanged=FILES-count)
        return source

    def run(self, binary):
        if self.visible:
            return self.search(binary, "here", "needle", 0)
        self.restore(binary)
        self.index_once(binary, self.changed or FILES)
        return self.metrics

    def sample(self, binary, emit, **labels):
        self.metrics = {}
        try:
            metrics = self.run(binary)
        except Exception as error:
            emit(**labels, **self.metrics, valid=False, failure=type(error).__name__)
            raise
        emit(**labels, **metrics, valid=True)
        return metrics


def batch(label, a, b, fixture, bins, emit):
    deltas = []
    samples = {"A": [], "B": []}
    arms = [("A", a), ("B", b)]
    for pair in range(PAIRS):
        for arm, build in (arms if pair % 2 == 0 else reversed(arms)):
            metrics = fixture.sample(bins[build], emit, batch=label, pair=pair, arm=arm, build=build)
            samples[arm].append(metrics)
        deltas.append(samples["B"][-1]["wall_ms"] - samples["A"][-1]["wall_ms"])
    stats = {arm: {key: spread([row[key] for row in values])
                   for key in ("wall_ms", "cpu_ms", "rss_bytes")} for arm, values in samples.items()}
    bounds = interval(deltas)
    emit(summary=label, quartiles=stats, delta_ms=spread(deltas), ci95_ms=bounds)
    return median(deltas), bounds, stats["A"]["wall_ms"][1]


def measure(fixture, bins, emit):
    floor = 10 if fixture.visible or fixture.changed else 100
    emit(files=FILES, messages=len(fixture.bodies), tokens_per_filler=fixture.tokens,
         changed_files=fixture.changed, visible_files=fixture.visible or FILES,
         commands_per_sample=1, minimum_ms=floor)
    fixture.prepare(bins)
    for name, binary in bins.items():
        fixture.sample(binary, emit, first_after_preflight=name)
    noise = []
    for label in ("noise1", "noise2"):
        delta, bounds, _ = batch(label, "candidate", "candidate", fixture, bins, emit)
        noise.append((delta, bounds))
    if not all(within_floor(delta, bounds, floor) for delta, bounds in noise):
        emit(verdict="noisy", noise_ms=[abs(delta) for delta, _ in noise])
        return "noisy"
    _, _, baseline = batch("comparison", "baseline", "candidate", fixture, bins, emit)
    emit(minimum_percent=100 * floor / baseline)
    if not fixture.visible:
        return "measured"
    _, slow, clean = batch("sensitivity", "candidate", "extra-scan", fixture, bins, emit)
    delta, restored, _ = batch("restoration", "candidate", "restored", fixture, bins, emit)
    if not within_floor(delta, restored, floor):
        emit(verdict="restoration inconclusive")
        return "restoration inconclusive"
    result = sensitivity(slow[0], floor, clean)
    emit(**result)
    return result["verdict"]


def main():
    require(sys.version_info >= (3, 11), "needs Python 3.11 or newer")
    check_statistics()
    base, head, compiler, sqlite, *paths = sys.argv[1:]
    require(len(paths) == 4, "expected four optimized binaries")
    bins = dict(zip(BUILDS, map(Path, paths)))
    hashes = {k: hashlib.sha256(v.read_bytes()).hexdigest() for k, v in bins.items()}
    require(hashes["candidate"] == hashes["restored"] != hashes["extra-scan"], "control builds")
    with tempfile.NamedTemporaryFile("w", dir="dist", prefix="timing-", suffix=".jsonl",
                                     delete=False) as log:
        case = "preflight"

        def emit(**data):
            print(json.dumps(dict(case=case, **data)), file=log, flush=True)

        emit(baseline=base, candidate=head, compiler=compiler, sqlite=sqlite, sha256=hashes,
             harness=hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
             python=platform.python_version(), flags="--release --opt 3",
             equal_builds=hashes["baseline"] == hashes["candidate"], pairs=PAIRS,
             platform=platform.platform(), affinity=sorted(os.sched_getaffinity(0))
             if hasattr(os, "sched_getaffinity") else None, waits_ms=0, load=os.getloadavg())
        print("raw:", Path(log.name).name)
        with tempfile.TemporaryDirectory() as tmp:
            for i in range(PAIRS):
                result, metrics = invoke(Path("/usr/bin/true"), [], Path(tmp))
                require(result.returncode == 0 and not result.stderr, "wrapper failed")
                emit(wrapper=i, **metrics)
        results = {}
        for case, tokens, changed, visible in [
            ("index-short", 8, 0, 0), ("index-long", 128, 0, 0),
            ("refresh-small", 32, 2, 0), ("refresh-large", 32, 16, 0),
            ("lookup-sparse", 64, 0, 4), ("lookup-dense", 64, 0, 28),
        ]:
            with tempfile.TemporaryDirectory() as tmp:
                fixture = Fixture(Path(tmp).resolve(), tokens, changed, visible)
                results[case] = measure(fixture, bins, emit)
                print(case, results[case])
        emit(results=results, load=os.getloadavg())
        require("noisy" not in results.values() and "restoration inconclusive" not in results.values()
                and "detected" in results.values(),
                "sensitivity not established; inspect raw observations")


if __name__ == "__main__":
    main()
