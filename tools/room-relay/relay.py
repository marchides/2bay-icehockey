#!/usr/bin/env python3
"""Private, two-player authoritative WebSocket room relay. No game state persists."""
from __future__ import annotations

import argparse
import asyncio
import json
import math
import secrets
import time
from contextlib import suppress
from dataclasses import dataclass, field
from urllib.parse import urlsplit

from aiohttp import WSMsgType, web

PROTOCOL = 2
MAX_MSG = 65_536
MAX_PEERS = 32
MAX_ROOMS = 16
MAX_SEQ = 2**53 - 1
ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
RATE = 120.0
BURST = 36.0
WAIT_TTL = 300
IDLE_TTL = 300
ROOM_TTL = 7200
QUEUE_SIZE = 32


@dataclass(eq=False)
class Peer:
    ws: web.WebSocketResponse
    queue: asyncio.Queue[str] = field(default_factory=lambda: asyncio.Queue(QUEUE_SIZE))
    room: Room | None = None
    role: str = ""
    tokens: float = BURST
    checked_at: float = field(default_factory=time.monotonic)
    violations: int = 0
    control_tokens: float = 8.0
    control_at: float = field(default_factory=time.monotonic)
    closing: bool = False

    def send(self, obj: dict) -> None:
        if self.closing:
            return
        try:
            self.queue.put_nowait(json.dumps(obj, separators=(",", ":"), ensure_ascii=False, allow_nan=False))
        except asyncio.QueueFull:
            self.closing = True
            asyncio.create_task(self.ws.close(code=1013, message=b"slow consumer"))

    def error(self, text: str) -> None:
        self.send({"type": "error", "message": text})

    def admit(self) -> bool:
        now = time.monotonic()
        self.tokens = min(BURST, self.tokens + (now - self.checked_at) * RATE)
        self.checked_at = now
        if self.tokens >= 1:
            self.tokens -= 1
            return True
        self.violations += 1
        if self.violations <= 2:
            self.error("Rate limit exceeded")
        if self.violations >= 6:
            self.closing = True
            asyncio.create_task(self.ws.close(code=1008, message=b"rate limit"))
        return False


@dataclass(eq=False)
class Room:
    code: str
    host: Peer
    guest: Peer | None = None
    started: bool = False
    input_seq: int = -1
    snapshot_seq: int = -1
    created: float = field(default_factory=time.monotonic)
    activity: float = field(default_factory=time.monotonic)


def whole(v, lo, hi):
    # JSON number encoders (including Godot) may serialize whole values as
    # 1.0. Reject booleans and fractions, then canonicalize on forwarding.
    return type(v) in (int, float) and lo <= v <= hi and math.isfinite(v) and v == int(v)


def finite(v, lo, hi):
    return type(v) in (int, float) and lo <= v <= hi and math.isfinite(v)


def validate_tree(obj, depth=0):
    # Only JSON types, shallow, bounded collections; no dynamic evaluation.
    if depth > 12:
        return False
    if obj is None or type(obj) is bool:
        return True
    if type(obj) in (int, float):
        return finite(obj, -MAX_SEQ, MAX_SEQ)
    if type(obj) is str:
        return len(obj) <= 4096
    if type(obj) is list:
        return len(obj) <= 512 and all(validate_tree(x, depth+1) for x in obj)
    if type(obj) is dict:
        return len(obj) <= 256 and all(
            type(k) is str and len(k) <= 128 and k not in ("__proto__", "prototype", "constructor")
            and validate_tree(v, depth+1) for k, v in obj.items()
        )
    return False


def actions(v, max_action):
    return type(v) is list and len(v) <= max_action+1 and all(whole(a, 0, max_action) for a in v) and len(v) == len(set(v))


def reject_nonfinite(_):
    raise ValueError("nonfinite JSON")


def unique_fields(pairs):
    obj = {}
    for key, value in pairs:
        if key in obj:
            raise ValueError("duplicate JSON field")
        obj[key] = value
    return obj


class Relay:
    def __init__(self, allowed_origins=(), wait_ttl=WAIT_TTL, idle_ttl=IDLE_TTL, room_ttl=ROOM_TTL):
        self.rooms: dict[str, Room] = {}
        self.peers: set[Peer] = set()
        self.pending = 0
        self.allowed_origins = set(allowed_origins)
        self.wait_ttl = wait_ttl
        self.idle_ttl = idle_ttl
        self.room_ttl = room_ttl

    def origin_ok(self, origin):
        # Native clients omit Origin. A browser must be from a loopback page
        # or an explicitly configured exact Origin. Origin is not authentication.
        if origin is None or origin in self.allowed_origins:
            return True
        try:
            u = urlsplit(origin)
            return u.scheme in ("http", "https") and u.hostname in ("localhost", "127.0.0.1", "::1") and not u.username and not u.password and not u.path and not u.query and not u.fragment
        except ValueError:
            return False

    def destroy(self, room, notify=True):
        if self.rooms.get(room.code) is not room:
            return
        del self.rooms[room.code]
        for p in (room.host, room.guest):
            if p is not None and p.room is room:
                p.room = None
                p.role = ""
                if notify:
                    p.send({"type": "peer", "connected": False})

    def disconnect(self, peer):
        self.peers.discard(peer)
        peer.closing = True
        if peer.room is not None:
            self.destroy(peer.room)

    def expire(self):
        now = time.monotonic()
        for room in list(self.rooms.values()):
            timeout = self.wait_ttl if room.guest is None else self.idle_ttl
            if now - room.activity > timeout or now - room.created > self.room_ttl:
                self.destroy(room)

    async def sweeper(self):
        while True:
            await asyncio.sleep(1)
            self.expire()

    def handle(self, peer, raw):
        if not peer.admit():
            return
        try:
            if len(raw.encode("utf-8")) > MAX_MSG:
                raise ValueError("large")
            obj = json.loads(raw, parse_constant=reject_nonfinite, object_pairs_hook=unique_fields)
            if type(obj) is not dict or type(obj.get("type")) is not str or not validate_tree(obj):
                raise ValueError("shape")
        except (ValueError, TypeError, RecursionError, OverflowError):
            peer.error("Malformed message")
            return
        typ = obj["type"]
        if typ in ("create", "join", "start", "leave"):
            now=time.monotonic()
            peer.control_tokens=min(8.0,peer.control_tokens+(now-peer.control_at)*2)
            peer.control_at=now
            if peer.control_tokens<1:
                peer.error("Room command rate limit exceeded")
                return
            peer.control_tokens-=1
        room = peer.room
        if typ in ("create", "join") and not whole(obj.get("protocol"), PROTOCOL, PROTOCOL):
            peer.error("Incompatible protocol; use HockeyLab v2")
            return
        if typ == "create":
            if set(obj) != {"type", "protocol"} or room is not None:
                peer.error("Already in a room" if room is not None else "Invalid create")
                return
            self.expire()
            if len(self.rooms) >= MAX_ROOMS:
                peer.error("Room capacity reached")
                return
            while True:
                code = "".join(secrets.choice(ALPHABET) for _ in range(6))
                if code not in self.rooms:
                    break
            room = Room(code, peer)
            self.rooms[code] = room
            peer.role, peer.room = "host", room
            peer.send({"type":"created", "code":code,"protocol":PROTOCOL})
            return
        if typ == "join":
            code = obj.get("code")
            if set(obj) != {"type","code","protocol"} or type(code) is not str or len(code) != 6 or not code.isascii() or not code.isalnum():
                peer.error("Invalid room code")
                return
            if room is not None:
                peer.error("Already in a room")
                return
            self.expire()
            room = self.rooms.get(code.upper())
            if room is None or room.host.closing or room.host.ws.closed:
                peer.error("Room not found")
                return
            if room.guest is not None:
                peer.error("Room is full")
                return
            room.guest = peer
            peer.role, peer.room = "guest", room
            room.activity = time.monotonic()
            peer.send({"type":"joined","code":room.code,"protocol":PROTOCOL})
            room.host.send({"type":"peer","connected":True})
            return
        if typ == "leave":
            if set(obj) != {"type"}:
                peer.error("Invalid leave")
                return
            if room is not None:
                self.destroy(room)
            else:
                peer.send({"type":"peer","connected":False})
            return
        if room is None or room.guest is None:
            peer.error("Room needs two players")
            return
        if typ == "start":
            if peer.role != "host" or room.started:
                peer.error("Only host can start once")
                return
            if set(obj) != {"type","home","away","coop","settings"} or not whole(obj.get("home"),0,54) or not whole(obj.get("away"),0,54) or obj["home"]==obj["away"] or type(obj.get("coop")) is not bool or type(obj.get("settings")) is not dict:
                peer.error("Invalid match settings")
                return
            obj["home"],obj["away"]=int(obj["home"]),int(obj["away"])
            room.started=True
            room.activity=time.monotonic()
            room.guest.send(obj)
            return
        if typ in ("input","snapshot") and not room.started:
            peer.error("Match not started")
            return
        if typ == "input":
            move=obj.get("move")
            if peer.role != "guest":
                peer.error("Only guest sends input")
                return
            if set(obj)!={"type","seq","move","down","taps"} or not whole(obj.get("seq"),0,MAX_SEQ) or type(move) is not list or len(move)!=2 or not all(finite(x,-1,1) for x in move) or not actions(obj.get("down"),10) or not actions(obj.get("taps"),13):
                peer.error("Invalid input")
                return
            if obj["seq"] <= room.input_seq:
                return
            obj["seq"]=int(obj["seq"])
            obj["down"]=[int(a) for a in obj["down"]]
            obj["taps"]=[int(a) for a in obj["taps"]]
            room.input_seq=obj["seq"]
            room.activity=time.monotonic()
            room.host.send(obj)
            return
        if typ == "snapshot":
            if peer.role != "host":
                peer.error("Only host sends snapshots")
                return
            if set(obj)!={"type","seq","state"} or not whole(obj.get("seq"),0,MAX_SEQ) or type(obj.get("state")) is not dict:
                peer.error("Invalid snapshot")
                return
            if obj["seq"] <= room.snapshot_seq:
                return
            obj["seq"]=int(obj["seq"])
            room.snapshot_seq=obj["seq"]
            room.activity=time.monotonic()
            room.guest.send(obj)
            return
        peer.error("Unknown message type")

    async def writer(self, peer):
        try:
            while True:
                text = await peer.queue.get()
                await asyncio.wait_for(peer.ws.send_str(text), timeout=1)
        except (ConnectionError, asyncio.TimeoutError, RuntimeError):
            peer.closing=True
            await peer.ws.close(code=1013,message=b"transport unavailable")

    async def socket(self, request):
        if not self.origin_ok(request.headers.get("Origin")):
            raise web.HTTPForbidden(text="Origin not allowed")
        if len(self.peers)+self.pending >= MAX_PEERS:
            raise web.HTTPServiceUnavailable(text="Relay capacity reached")
        if not web.WebSocketResponse().can_prepare(request).ok:
            raise web.HTTPBadRequest(text="WebSocket required")
        ws=web.WebSocketResponse(heartbeat=20, max_msg_size=MAX_MSG, compress=False, writer_limit=65_536)
        self.pending+=1
        try:
            await ws.prepare(request)
            peer=Peer(ws)
            self.peers.add(peer)
        finally:
            self.pending-=1
        writer=asyncio.create_task(self.writer(peer))
        try:
            async for message in ws:
                if message.type == WSMsgType.TEXT:
                    self.handle(peer,message.data)
                elif message.type == WSMsgType.BINARY and peer.admit():
                    peer.error("Use JSON text")
                elif message.type == WSMsgType.ERROR:
                    break
        finally:
            self.disconnect(peer)
            writer.cancel()
            with suppress(asyncio.CancelledError):
                await writer
        return ws

    async def health(self, _request):
        return web.json_response({"status":"ok","rooms":len(self.rooms),"clients":len(self.peers)},headers={"Cache-Control":"no-store"})

    async def lifecycle(self, _app):
        task=asyncio.create_task(self.sweeper())
        yield
        task.cancel()
        with suppress(asyncio.CancelledError):
            await task
        for room in list(self.rooms.values()):
            self.destroy(room,False)
        await asyncio.gather(*(p.ws.close(code=1001,message=b"relay stopping") for p in list(self.peers)),return_exceptions=True)

    def app(self):
        app=web.Application(client_max_size=MAX_MSG)
        app.router.add_get("/healthz",self.health)
        app.router.add_get("/ws",self.socket)
        app.router.add_get("/",self.socket)
        app.cleanup_ctx.append(self.lifecycle)
        return app


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--host",choices=("127.0.0.1","::1"),default="127.0.0.1",help="Private loopback bind only")
    parser.add_argument("--port",type=int,default=39740)
    parser.add_argument("--allow-origin",action="append",default=[],help="Exact additional browser Origin (explicit private preview only)")
    args=parser.parse_args()
    web.run_app(Relay(args.allow_origin).app(),host=args.host,port=args.port,access_log=None)
