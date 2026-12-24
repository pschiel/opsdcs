"""Run isolated cargo hook checks through opsdcs-api and persist each result."""

from __future__ import annotations

import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import subprocess
import sys
import time
from typing import Any
from urllib.request import Request, urlopen


BASE_URL = "http://127.0.0.1:31491"
DCS_CONTROL = Path(__file__).resolve().parents[4] / "skills/dcs/scripts/dcs_control.py"
POLL_INTERVAL = 0.5
CARGO_TIMEOUT = 45.0
SKIPPED_TYPES = {
    "oc_arleigh_burke_iia": "oversized ship is not meaningful in the ground-hook fixture",
}


def timestamp():
    return datetime.now(timezone.utc).isoformat()


def request(method, route, body=None, timeout=15.0) -> Any:
    data = None
    headers = {}
    if body is not None:
        data = json.dumps(body).encode("utf-8")
        headers["Content-Type"] = "application/json"
    req = Request(BASE_URL + route, data=data, headers=headers, method=method)
    with urlopen(req, timeout=timeout) as response:
        content = response.read()
    return json.loads(content) if content else None


def lua(code) -> Any:
    return request("POST", "/lua", {"env": "sse", "code": code})


def load_harness(harness_path):
    path = harness_path.resolve().as_posix()
    result = lua(
        "SlingCargoTestAutoRun=false; "
        f"local ok,err=pcall(dofile,[[{path}]]); "
        "return {ok=ok,error=ok and nil or tostring(err)}"
    )
    if not result or not result.get("ok"):
        raise RuntimeError(f"failed to load harness: {result}")


def prepare_mission(mission_path, harness_path, restart):
    # dcs_control.py waits for the start in dcs.log; no requests while DCS loads.
    action = ["restart"] if restart else ["start", str(mission_path.resolve())]
    subprocess.run([sys.executable, str(DCS_CONTROL), "mission", *action], check=True)
    load_harness(harness_path)
    request("POST", "/mission/unpause")


def result_summary() -> dict[str, Any]:
    return lua(
        "local p=SlingCargoTest and SlingCargoTest.seriesProgress or {}; "
        "local r=SlingCargoTest and SlingCargoTest.seriesResults and "
        "SlingCargoTest.seriesResults[1] or {}; "
        "local c=r.cycleOutcome or {}; "
        "return {progress=p,result={status=r.status,passed=r.passed,reason=r.reason,"
        "typeName=r.typeName,mass=r.mass,helicopterHit=c.helicopterHit or false,"
        "helicopterLifeLoss=c.helicopterLifeLoss or 0,maxCargoSpeed=c.maxCargoSpeed or 0,"
        "maxCargoTilt=c.maxCargoTilt or 0,maxCargoAGLChange=c.maxCargoAGLChange or 0,"
        "maxCargoHorizontalShift=c.maxCargoHorizontalShift or 0}}"
    )


def run_cargo(cargo, progress=""):
    type_name = json.dumps(cargo["typeName"])
    mass = float(cargo["mass"])
    box = cargo.get("box")
    reach = ""
    if box and cargo.get("boundsValid"):
        # Largest footprint extents from the model origin (x forward, z lateral).
        reach_x = max(abs(box["min"]["x"]), abs(box["max"]["x"]))
        reach_z = max(abs(box["min"]["z"]), abs(box["max"]["z"]))
        reach = f",reachX={reach_x:.3f},reachZ={reach_z:.3f}"
    label = f",progress={json.dumps(progress)}" if progress else ""
    lua(f"return SlingCargoTest.runSeries({{{{typeName={type_name},mass={mass:g}{reach}{label}}}}})")
    deadline = time.monotonic() + CARGO_TIMEOUT
    while time.monotonic() < deadline:
        summary = result_summary()
        if not summary:
            raise RuntimeError("empty cargo progress response")
        if summary.get("progress", {}).get("status") == "complete":
            return summary["result"]
        time.sleep(POLL_INTERVAL)
    try:
        lua("SlingCargoTest.stopSeries(); return true")
    except Exception:
        pass
    return {
        "status": "failed",
        "passed": False,
        "reason": "host timeout waiting for cargo cycle",
        "typeName": cargo["typeName"],
        "mass": cargo["mass"],
        "helicopterHit": True,
    }


def update_summary(report):
    statuses = [result["status"] for result in report["results"]]
    report["updatedAt"] = timestamp()
    report["summary"] = {
        "tested": len(statuses),
        "working": statuses.count("working"),
        "notFullyWorking": statuses.count("not_fully_working"),
        "skipped": statuses.count("skipped"),
    }


def save_report(path, report):
    update_summary(report)
    temporary = path.with_suffix(path.suffix + ".tmp")
    temporary.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    temporary.replace(path)


def parse_args():
    script_dir = Path(__file__).resolve().parent
    mod_root = script_dir.parent
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--inventory",
        type=Path,
        default=mod_root / "Shapes" / "Sources" / "cargo_collision_bounds.json",
    )
    parser.add_argument(
        "--report",
        type=Path,
        default=Path(os.environ.get("TEMP", script_dir)) / "sling-cargo-validation.json",
    )
    parser.add_argument(
        "--mission",
        type=Path,
        default=mod_root / "Missions" / "Single" / "Sling Cargo - Caucasus - Test Harness.miz",
    )
    parser.add_argument("--start-index", type=int, default=1)
    parser.add_argument("--stop-index", type=int)
    parser.add_argument("--types", help="comma-separated typeNames to test, in this order")
    return parser.parse_args()


def main():
    args = parse_args()
    inventory = json.loads(args.inventory.read_text(encoding="utf-8"))
    cargos = inventory["results"]
    if args.stop_index is not None:
        cargos = [cargo for cargo in cargos if cargo["index"] <= args.stop_index]
    cargos = [cargo for cargo in cargos if cargo["index"] >= args.start_index]
    if args.types:
        order = [name.strip() for name in args.types.split(",") if name.strip()]
        by_type = {cargo["typeName"]: cargo for cargo in cargos}
        unknown = [name for name in order if name not in by_type]
        if unknown:
            raise SystemExit(f"unknown typeNames: {', '.join(unknown)}")
        cargos = [by_type[name] for name in order]

    if args.report.exists():
        report = json.loads(args.report.read_text(encoding="utf-8"))
    else:
        report = {
            "inventory": args.inventory.resolve().as_posix(),
            "startedAt": timestamp(),
            "results": [],
        }
    completed = {result["typeName"] for result in report["results"]}
    for type_name, reason in SKIPPED_TYPES.items():
        existing = next((item for item in report["results"] if item["typeName"] == type_name), None)
        if existing:
            existing.update(status="skipped", reason=reason, helicopterHit=None)
        else:
            cargo = next((item for item in inventory["results"] if item["typeName"] == type_name), None)
            if cargo:
                report["results"].append({
                    "index": cargo["index"],
                    "typeName": type_name,
                    "mass": cargo["mass"],
                    "status": "skipped",
                    "reason": reason,
                    "helicopterHit": None,
                    "testedAt": timestamp(),
                    "testMode": "excluded from ground-hook fixture",
                })
        completed.add(type_name)
    report["results"].sort(key=lambda item: item["index"])
    save_report(args.report, report)
    cargos = [cargo for cargo in cargos if cargo["typeName"] not in completed]
    if not cargos:
        print("No untested cargo remains in the selected range.")
        return

    restart_required = False
    mission_ready = False
    for position, cargo in enumerate(cargos, 1):
        if not mission_ready or restart_required:
            prepare_mission(args.mission, Path(__file__).with_name("cargo-test-harness.lua"), mission_ready)
            mission_ready = True
            restart_required = False

        print(
            f"[{position}/{len(cargos)}] testing inventory {cargo['index']}: "
            f"{cargo['typeName']} ({cargo['mass']} kg)",
            flush=True,
        )
        try:
            raw = run_cargo(cargo, f"{position}/{len(cargos)}")
        except Exception as error:
            raw = {
                "status": "failed",
                "passed": False,
                "reason": f"host/API error: {error}",
                "typeName": cargo["typeName"],
                "mass": cargo["mass"],
                "helicopterHit": True,
            }

        status = "working" if raw.get("passed") and not raw.get("helicopterHit") else "not_fully_working"
        result = {
            "index": cargo["index"],
            "typeName": cargo["typeName"],
            "mass": cargo["mass"],
            "status": status,
            "reason": raw.get("reason"),
            "helicopterHit": bool(raw.get("helicopterHit")),
            "helicopterLifeLoss": raw.get("helicopterLifeLoss", 0),
            "maxCargoSpeed": raw.get("maxCargoSpeed", 0),
            "maxCargoTilt": raw.get("maxCargoTilt", 0),
            "maxCargoAGLChange": raw.get("maxCargoAGLChange", 0),
            "maxCargoHorizontalShift": raw.get("maxCargoHorizontalShift", 0),
            "testedAt": timestamp(),
            "testMode": "continuous hooked-hold telemetry",
        }
        report["results"].append(result)
        report["results"].sort(key=lambda item: item["index"])
        save_report(args.report, report)
        print(
            f"  {status}: {result['reason']}"
            f"; heliLoss={result['helicopterLifeLoss']}; speed={result['maxCargoSpeed']}",
            flush=True,
        )
        restart_required = status != "working"

    request("POST", "/mission/pause")
    print(json.dumps(report["summary"], sort_keys=True))


if __name__ == "__main__":
    main()
