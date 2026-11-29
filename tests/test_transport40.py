#!/usr/bin/env python3
"""Actual multi-process Godot/ENet loopback tests; no game scene or player save.

The UDP proxy delays/reorders/drops ENet datagrams (including reliable traffic),
so action retransmission is exercised below the application layer.
"""
import argparse
import heapq
import json
import random
import socket
import subprocess
import tempfile
import threading
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ENGINE = ROOT / ".tools/Godot.app/Contents/MacOS/Godot"
RELAY_ROOT = ROOT
checks = []
children = []


def check(ok, label):
    checks.append({"ok": bool(ok), "label": label})
    if not ok:
        print("FAIL", label, flush=True)


def free_port():
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        sock.bind(("127.0.0.1", 0))
        return sock.getsockname()[1]


class ImpairedUDP(threading.Thread):
    def __init__(self, target_port, delay=.035, jitter=.020, loss=.15):
        super().__init__(daemon=True)
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.sock.bind(("127.0.0.1", 0))
        self.sock.settimeout(.005)
        self.port = self.sock.getsockname()[1]
        self.target = ("127.0.0.1", target_port)
        self.client = None
        self.rng = random.Random(4001)
        self.delay, self.jitter, self.loss = delay, jitter, loss
        self.queue = []
        self.sequence = 0
        self.running = True
        self.received = self.dropped = self.forwarded = 0

    def run(self):
        while self.running:
            try:
                data, address = self.sock.recvfrom(65536)
                self.received += 1
                destination = self.client if address == self.target else self.target
                if address != self.target:
                    self.client = address
                if destination is not None:
                    if self.rng.random() < self.loss:
                        self.dropped += 1
                    else:
                        self.sequence += 1
                        due = time.monotonic() + max(0, self.delay + self.rng.uniform(-self.jitter, self.jitter))
                        heapq.heappush(self.queue, (due, self.sequence, data, destination))
            except socket.timeout:
                pass
            except OSError:
                break
            while self.queue and self.queue[0][0] <= time.monotonic():
                _, _, data, destination = heapq.heappop(self.queue)
                self.sock.sendto(data, destination)
                self.forwarded += 1

    def close(self):
        self.running = False
        self.join(1)
        self.sock.close()


def spawn(directory, name, script, project_path=ROOT, **options):
    log = directory / (name + ".log")
    stream = log.open("w")
    command = [str(ENGINE), "--headless", "--path", str(project_path), "--script", script,
               "--log-file", str(directory / (name + "-engine.log")), "--"]
    command.extend(f"--{key.replace('_', '-')}={value}" for key, value in options.items())
    process = subprocess.Popen(command, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT)
    process.test_name = name
    children.append((process, stream))
    return process


def wait_json(path, timeout=12):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        try:
            return json.loads(path.read_text())
        except (FileNotFoundError, json.JSONDecodeError):
            time.sleep(.04)
    raise RuntimeError("Timed out waiting for " + str(path))


def peer(directory, name, mode, port, room="", role="client", **extra):
    output = directory / (name + ".json")
    ready = directory / (name + "-ready.json")
    process = spawn(directory, name, "res://tests/test_transport40_peer.gd", mode=mode, role=role,
                    port=port, room=room, out=output, ready_file=ready, tag=name, **extra)
    return process, output, ready


def run_mode(directory, mode):
    port = free_port()
    if mode == "relay":
        spawn(directory, "relay-server", "res://services/relay/server.gd", port=port,
              project_path=RELAY_ROOT, bind="127.0.0.1", runtime=60, report=directory / "relay-stats.json")
        time.sleep(.35)
    close = directory / (mode + "-close")
    host, host_out, host_ready = peer(directory, mode + "-host", mode, port, role="host", close_file=close, timeout=55)
    host_info = wait_json(host_ready)
    room = host_info["room_code"]
    check(host_info["local_id"] == 1 and host_info["members"] == [1], mode + " logical host is one")
    if mode == "relay":
        check(len(room) == 8 and room != "DIRECT", "relay random eight-character room code")
    clients = [peer(directory, f"{mode}-member{i}", mode, port, room, leave_after=3, large="yes" if i == 0 else "no") for i in range(3)]
    ids = [wait_json(ready)["local_id"] for _, _, ready in clients]
    check(set(ids) == {2, 3, 4}, mode + " exactly four logical members")
    for name, params in [("full", {}), ("password", {"secret": "incorrect"}), ("version", {"attack": "version"}), ("hello_type", {"attack": "hello_type"})]:
        _, output, _ = peer(directory, mode + "-bad-" + name, mode, port, room, **params)
        result = wait_json(output)
        check(not result["ready"] and bool(result["failure"]), mode + " rejects " + name)
    for _, output, _ in clients:
        result = wait_json(output)
        check(result["acks"] == list(range(10)), mode + " reliable ten actions ACK once in order " + output.stem)
        check(result["snapshots"] > 5 and result["sender_errors"] == 0, mode + " actual ordered snapshots and verified origin " + output.stem)
        check(result["stats"]["sent_bytes"] > 0 and result["stats"]["received_bytes"] > 0,
              mode + " actual encoded payload byte counters " + output.stem)
    check(wait_json(clients[0][1])["large_ack"], mode + " real compressed multichunk Vector2 state reaches host")
    time.sleep(.2)
    # Attacks occur after admission, not only at initial handshake.
    for attack in ["spoof", "target", "oversize", "variant", "badseq"]:
        _, output, _ = peer(directory, mode + "-attack-" + attack, mode, port, room, attack=attack)
        result = wait_json(output)
        check(result["ready"] and bool(result["disconnected"]), mode + " admitted malicious peer rejected: " + attack)
        check(host.poll() is None, mode + " honest host survives " + attack)
        time.sleep(.1)
    # Reused logical IDs must not inherit the prior peer's receive sequence.
    _, output, _ = peer(directory, mode + "-rejoin", mode, port, room, leave_after=1)
    result = wait_json(output)
    check(result["acks"] == list(range(10)), mode + " logical slot reuse clears old sequence state")
    # Real ENet loss/retransmission through one outbound NAT-like UDP socket.
    proxy = ImpairedUDP(port)
    proxy.start()
    _, output, _ = peer(directory, mode + "-impaired", mode, proxy.port, room, leave_after=4.5, timeout=15)
    result = wait_json(output, 18)
    proxy.close()
    check(result["acks"] == list(range(10)), mode + " reliable action retransmission under real UDP loss")
    check(result["snapshots"] > 10, mode + " snapshots continue under real UDP jitter/loss")
    check(proxy.dropped > 0 and proxy.forwarded > 20, mode + " test actually dropped and forwarded datagrams")
    # Keep one peer connected to observe host closure, not just self-close.
    _, last_out, last_ready = peer(directory, mode + "-waiting", mode, port, room, timeout=25)
    wait_json(last_ready)
    time.sleep(.3)
    close.touch()
    final = wait_json(last_out)
    check(bool(final["disconnected"]) and not final["failure"], mode + " host close reaches remaining members")
    host_result = wait_json(host_out)
    check(host_result["sender_errors"] == 0 and host_result["inputs"] > 50, mode + " host receives verified real input channel")
    check(host_result["stats"]["sent_bytes"] > 0 and host_result["stats"]["received_bytes"] > 300000,
          mode + " host payload bytes include real chunk transfer")
    check(host_result["large_received"] == 1 and not host_result["codec_errors"], mode + " complete large payload emitted once")
    check(len(host_result["joined"]) >= 8 and len(host_result["left"]) >= 7, mode + " join/leave signals")
    check(all(action["index"] >= 0 for action in host_result["actions"]), mode + " attacks never reach application")
    if mode == "relay":
        check(host_result["stale_target_packets"] >= 4 and not host_result["disconnected"],
              "relay drops late reliable actions and snapshots for departed members without kicking host")
        # Room explosion bound is exercised over real connections from one source IP.
        cap_hosts = [peer(directory, f"cap-host-{i}", mode, port, role="host", leave_after=2.5) for i in range(5)]
        results = [wait_json(output) for _, output, _ in cap_hosts]
        check(sum(bool(r["ready"]) for r in results) == 4, "relay per-IP creation cap: four rooms")
        check(sum(bool(r["failure"]) for r in results) == 1, "fifth room rejected without disrupting other rooms")
        # Abrupt host process death must still close its relay room within the idle bound.
        crash, _, ready = peer(directory, "relay-crash-host", mode, port, role="host", timeout=30)
        crash_info = wait_json(ready)
        _, output, ready = peer(directory, "relay-crash-client", mode, port, crash_info["room_code"], timeout=25)
        wait_json(ready);time.sleep(.3);crash.kill();crash.wait(3)
        result = wait_json(output, 23)
        check(bool(result["disconnected"]) and not result["failure"], "relay informs clients when host process dies abruptly")
    return {"mode": mode, "proxy": {"received": proxy.received, "dropped": proxy.dropped, "forwarded": proxy.forwarded}, "host": host_result}


def main():
    global ENGINE, RELAY_ROOT
    parser = argparse.ArgumentParser()
    parser.add_argument("--engine", type=Path, default=ENGINE)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--relay-project", type=Path, default=ROOT)
    args = parser.parse_args()
    ENGINE = args.engine
    RELAY_ROOT = args.relay_project
    directory = args.output or Path(tempfile.mkdtemp(prefix="homeward-transport40-"))
    directory.mkdir(parents=True, exist_ok=True)
    started = time.monotonic()
    modes = []
    try:
        unit = spawn(directory, "protocol", "res://tests/test_transport40_protocol.gd")
        check(unit.wait(10) == 0, "protocol unit tests")
        for mode in ["direct", "relay"]:
            modes.append(run_mode(directory, mode))
    except Exception as error:
        check(False, str(error))
        (directory / "direct-close").touch()
        (directory / "relay-close").touch()
        time.sleep(.3)
    finally:
        for process, stream in children:
            if process.poll() is None:
                if process.test_name != "relay-server":
                    try:
                        process.wait(1)
                    except subprocess.TimeoutExpired:
                        pass
                if process.poll() is None:
                    process.terminate()
                try:
                    process.wait(3)
                except subprocess.TimeoutExpired:
                    process.kill()
            if process.test_name not in ["relay-server", "relay-crash-host"]:
                check(process.returncode == 0, "clean native exit: " + process.test_name)
            stream.close()
        for log in directory.glob("*.log"):
            text = log.read_text(errors="replace")
            check("Program crashed" not in text and "SCRIPT ERROR:" not in text and "ERROR:" not in text,
                  "no engine/script error: " + log.name)
    result = {"checks": len(checks), "failures": sum(not c["ok"] for c in checks), "records": checks,
              "modes": modes, "seconds": time.monotonic() - started, "directory": str(directory),
              "formal_save_io": False, "internet_io": False}
    (directory / "result.json").write_text(json.dumps(result, ensure_ascii=False, indent=2))
    print("TRANSPORT40", result["checks"], "checks", result["failures"], "failures", directory, flush=True)
    return 0 if result["failures"] == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
