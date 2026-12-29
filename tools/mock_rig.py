"""Development stand-in for both ESP32 boards. SIMULATED - not hardware.

    pip install websockets pillow
    python tools/mock_rig.py

Camera:     http://<laptop-ip>:8081/stream   (MJPEG)
Controller: ws://<laptop-ip>:8082            (PROVISIONAL protocol)

Type  o = toggle obstacle,  u = unknown obstacle,  q = quit  (then Enter).
Use only on a trusted network. Replace with Person 4's simulator when ready.
"""
import argparse
import asyncio
import io
import json
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

from PIL import Image, ImageDraw
import websockets

VERSION = 1


class Rover:
    def __init__(self, timeout=1.0):
        self.timeout = timeout
        self.mode = "manual"
        self.state = "idle"
        self.obstacle = "clear"
        self.estop = False
        self.auto_state = "stopped"
        self.last_seen = time.monotonic()

    def halt(self, state="idle"):
        self.state = state
        if self.auto_state != "stopped":
            self.auto_state = "stopped"
            self.mode = "manual"

    def tick(self):
        if time.monotonic() - self.last_seen > self.timeout:
            if self.state == "moving" or self.mode == "autonomous":
                print("watchdog: link silent, stopping")
                self.halt()

    def telemetry(self):
        return {"version": VERSION, "type": "telemetry", "payload": {
            "simulated": True, "state": self.state, "mode": self.mode,
            "obstacle": self.obstacle, "emergency_stop": self.estop,
            "auto_state": self.auto_state,
            "capabilities": ["drive", "gripper", "autonomous"]}}

    def command(self, name, payload):
        """Return None if accepted, else the rejection reason."""
        if name == "stop":
            self.halt()
        elif name == "emergency_stop":
            self.halt("emergency_stopped")
            self.estop = True
        elif name == "reset_emergency_stop":
            self.estop = False
            self.state = "idle"
        elif self.estop:
            return "emergency stop active"
        elif name == "drive":
            speed = payload.get("speed_percent")
            direction = payload.get("direction")
            if direction not in ("forward", "backward", "left", "right"):
                return "bad direction"
            if not isinstance(speed, int) or not 0 <= speed <= 100:
                return "speed out of range"
            if self.mode != "manual":
                return "not in manual mode"
            if direction == "forward" and self.obstacle != "clear":
                return "obstacle " + self.obstacle
            self.state = "moving"
        elif name == "gripper":
            if payload.get("action") not in ("open", "close"):
                return "bad action"
        elif name == "set_mode":
            if payload.get("mode") != "manual":
                return "unsupported mode"
            self.halt()
            self.mode = "manual"
        elif name == "autonomous":
            action = payload.get("action")
            if action == "start":
                if self.obstacle != "clear":
                    return "obstacle " + self.obstacle
                self.mode, self.auto_state = "autonomous", "scanning"
            elif action in ("pause", "stop"):
                self.halt()
            else:
                return "bad action"
        else:
            return "unknown command"
        return None

    def handle(self, text):
        """Return the reply dict, or None when no reply is due."""
        try:
            msg = json.loads(text)
            if msg["version"] != VERSION:
                return None
            self.last_seen = time.monotonic()
            if msg["type"] != "command":
                return None
            reason = self.command(msg["name"], msg.get("payload", {}))
            reply = {"version": VERSION, "type": "ack",
                     "message_id": msg["message_id"],
                     "status": "rejected" if reason else "accepted"}
            if reason:
                reply["reason"] = reason
            return reply
        except (ValueError, KeyError, TypeError, AttributeError):
            return None


def make_frame(n):
    image = Image.new("RGB", (640, 480), (112, 84, 58))
    draw = ImageDraw.Draw(image)
    for x in range(60, 640, 130):
        y = (n * 6 + x) % 520 - 40
        draw.ellipse((x, y, x + 50, y + 34), fill=(84, 160, 66))
    draw.rectangle((0, 0, 640, 28), fill=(0, 0, 0))
    draw.text((10, 8), f"SIMULATED CAMERA - frame {n}", fill=(255, 255, 255))
    out = io.BytesIO()
    image.save(out, "JPEG", quality=70)
    return out.getvalue()


class Camera(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/stream":
            self.send_error(404)
            return
        self.send_response(200)
        self.send_header("Content-Type",
                         "multipart/x-mixed-replace; boundary=frame")
        self.end_headers()
        n = 0
        try:
            while True:
                jpeg = make_frame(n)
                head = ("--frame\r\nContent-Type: image/jpeg\r\n"
                        f"Content-Length: {len(jpeg)}\r\n\r\n")
                self.wfile.write(head.encode() + jpeg + b"\r\n")
                n += 1
                time.sleep(0.1)
        except (BrokenPipeError, ConnectionError):
            pass

    def log_message(self, *args):
        pass


async def main(host, camera_port, control_port):
    rover = Rover()

    async def session(socket):
        async def publish():
            while True:
                rover.tick()
                await socket.send(json.dumps(rover.telemetry()))
                await asyncio.sleep(0.25)

        publisher = asyncio.create_task(publish())
        try:
            async for text in socket:
                reply = rover.handle(text)
                if reply:
                    await socket.send(json.dumps(reply))
        except websockets.ConnectionClosed:
            pass
        finally:
            publisher.cancel()
            rover.halt()

    server = ThreadingHTTPServer((host, camera_port), Camera)
    server.daemon_threads = True
    threading.Thread(target=server.serve_forever, daemon=True).start()
    loop = asyncio.get_running_loop()
    async with websockets.serve(session, host, control_port, max_size=8192):
        print(f"SIMULATOR camera :{camera_port}/stream  control :{control_port}")
        while True:
            line = await loop.run_in_executor(None, sys.stdin.readline)
            key = line.strip()
            if key == "q" or not line:
                break
            if key == "o":
                rover.obstacle = ("clear" if rover.obstacle == "detected"
                                  else "detected")
            elif key == "u":
                rover.obstacle = "unknown"
            print("obstacle:", rover.obstacle)
    server.shutdown()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="NIRAI mock rig")
    parser.add_argument("--host", default="0.0.0.0")
    parser.add_argument("--camera-port", type=int, default=8081)
    parser.add_argument("--control-port", type=int, default=8082)
    args = parser.parse_args()
    asyncio.run(main(args.host, args.camera_port, args.control_port))
