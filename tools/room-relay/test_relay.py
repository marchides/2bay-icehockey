#!/usr/bin/env python3
"""Real aiohttp WebSocket clients against a separate ephemeral loopback server."""
import asyncio
import json
import re
from aiohttp import ClientSession, WSServerHandshakeError, WSMsgType, web
from relay import Relay

checks=0
def check(ok,label):
    global checks
    assert ok,label
    checks+=1
    print("PASS",label,flush=True)

async def recv(ws):
    msg=await asyncio.wait_for(ws.receive(),2)
    assert msg.type==WSMsgType.TEXT,(msg.type,msg.data)
    return json.loads(msg.data)

async def err(ws,label):
    check((await recv(ws)).get("type")=="error",label)

async def no_message(ws,label):
    try:
        await asyncio.wait_for(ws.receive(),.06)
    except asyncio.TimeoutError:
        check(True,label)
    else:
        raise AssertionError(label)

async def main():
    r=Relay(wait_ttl=.4,idle_ttl=.4,room_ttl=20)
    runner=web.AppRunner(r.app());await runner.setup()
    site=web.TCPSite(runner,"127.0.0.1",0);await site.start()
    port=site._server.sockets[0].getsockname()[1]
    url=f"http://127.0.0.1:{port}"
    try:
        async with ClientSession() as session:
            try:
                await session.ws_connect(url+"/ws",origin="https://outside.invalid")
            except WSServerHandshakeError as e:
                check(e.status==403,"browser origin denied")
            else:
                raise AssertionError("unexpected origin accepted")
            async with session.ws_connect(url+"/ws",origin="http://localhost:3000") as h:
                async with session.ws_connect(url+"/ws") as g:
                    async with session.ws_connect(url+"/") as third:
                        await h.send_str("{broken")
                        await err(h,"malformed JSON rejected")
                        await h.send_str('{"type":"create","type":"join"}')
                        await err(h,"duplicate JSON key rejected")
                        async with session.ws_connect(url+"/ws") as old:
                            for request in ({"type":"create"}, {"type":"create","protocol":1}, {"type":"create","protocol":True}, {"type":"join","code":"ABCDEF"}):
                                await old.send_json(request)
                                rejection=await recv(old)
                                check(rejection.get("type")=="error" and "Incompatible" in rejection.get("message",""),"mixed protocol rejected")
                            check(not r.rooms,"incompatible device cannot create room")
                        await h.send_json({"type":"create","protocol":2})
                        created=await recv(h)
                        code=created["code"]
                        check(created["type"]=="created" and created["protocol"]==2 and re.fullmatch("[A-Z0-9]{6}",code),"random six-character room")
                        start={"type":"start","home":53,"away":54,"coop":True,"settings":{"skaters":5,"period_minutes":1}}
                        await h.send_json(start);await err(h,"start rejected before join")
                        await g.send_json({"type":"join","protocol":2,"code":"ZZZZZZ"});await err(g,"unknown room rejected")
                        await g.send_json({"type":"join","protocol":2,"code":code.lower()})
                        check(await recv(g)=={"type":"joined","protocol":2,"code":code},"guest joined")
                        check(await recv(h)=={"type":"peer","connected":True},"host notified")
                        await third.send_json({"type":"join","protocol":2,"code":code});await err(third,"third rejected")
                        await g.send_json(start);await err(g,"guest cannot start")
                        inp={"type":"input","seq":0,"move":[.5,-1],"down":[4,10],"taps":[6,11,12,13]}
                        await g.send_json(inp);await err(g,"input before start rejected")
                        await h.send_json(start);check(await recv(g)==start,"match settings relayed")
                        await h.send_json(start);await err(h,"duplicate start rejected")
                        await h.send_json(inp);await err(h,"host input rejected")
                        snap={"type":"snapshot","seq":0,"state":{"payload":"x"*4000,"tiles":[i for i in range(12)],"score":[2,1]}}
                        await g.send_json(snap);await err(g,"guest snapshot rejected")
                        await g.send_json(inp);check(await recv(h)==inp,"guest input relayed")
                        await h.send_json(snap);check(await recv(g)==snap,"host snapshot relayed")
                        await g.send_json(inp);await no_message(h,"stale seq dropped")
                        await g.send_json({**inp,"seq":1,"move":[2,0]});await err(g,"out of bounds axes rejected")
                        await g.send_json({**inp,"seq":1,"taps":[14]});await err(g,"invalid action rejected")
                        await g.send_json({**inp,"seq":1,"down":[4,4]});await err(g,"duplicate action rejected")
                        # 50KiB snapshot as bounded structured frame (individual strings max 4096).
                        large={"type":"snapshot","seq":1,"state":{"entries":["x"*4000]*12}}
                        await h.send_json(large);check(await recv(g)==large,"48KiB snapshot relayed")
                        # Concurrent low-latency payloads both directions.
                        ins=[{**inp,"seq":i} for i in range(1,16)]
                        snaps=[{**snap,"seq":i} for i in range(2,17)]
                        await asyncio.gather(*(g.send_json(x) for x in ins),*(h.send_json(x) for x in snaps))
                        check([await recv(h) for _ in ins]==ins,"simultaneous ordered inputs")
                        check([await recv(g) for _ in snaps]==snaps,"simultaneous ordered snapshots")
                        await h.send_json({"type":"chat","text":"should not relay"})
                        await err(h,"arbitrary relay rejected")
                        await g.send_json({"type":"leave"})
                        check(await recv(h)=={"type":"peer","connected":False},"host notified on leave")
                        check(await recv(g)=={"type":"peer","connected":False},"guest detached")
                        check(not r.rooms,"room destroyed")
                        await h.send_json({"type":"create","protocol":2});new=(await recv(h))["code"]
                        check(new!=code,"new room identity")
                        await g.send_json({"type":"join","protocol":2,"code":new});check((await recv(g))["type"]=="joined","same transport can rejoin")
                        await recv(h)
                        await g.close()
                        check(await recv(h)=={"type":"peer","connected":False},"transport disconnect notified")
                        check(not r.rooms,"disconnect cleans room")
                        await h.send_json({"type":"create","protocol":2});waiting=await recv(h)
                        await asyncio.sleep(1.2)
                        check(await recv(h)=={"type":"peer","connected":False},"waiting room expiry")
                        check(not r.rooms,"expiry cleans room")
                        # Rate limiting separate fresh peer, malformed packets count.
                        for _ in range(70):
                            if third.closed:break
                            try:await third.send_str("{bad")
                            except ConnectionError:break
                        saw=False
                        for _ in range(80):
                            try:
                                msg=await asyncio.wait_for(third.receive(),1)
                            except asyncio.TimeoutError:break
                            if msg.type==WSMsgType.TEXT and json.loads(msg.data).get("message")=="Rate limit exceeded":saw=True
                            if msg.type in (WSMsgType.CLOSE,WSMsgType.CLOSED,WSMsgType.ERROR):break
                        check(saw or third.closed,"rate burst bounded and disconnect")
                    await h.close()
            async with session.get(url+"/healthz") as response:
                data=await response.json()
                check(response.status==200 and data["rooms"]==0 and data["clients"]==0,"no leaked rooms/clients")
        print("TOTAL",checks,flush=True)
    finally:
        await runner.cleanup()

asyncio.run(main())
