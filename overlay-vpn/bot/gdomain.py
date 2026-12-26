from kyt import *

_LAST={}
async def _rp(event,msg,**kw):
	ch=event.chat_id
	try:
		await event.delete()
	except:
		pass
	try:
		_m=_LAST.get(ch)
		if _m:
			await _m.delete()
	except:
		pass
	try:
		async for _x in bot.iter_messages(ch,limit=4):
			if _x.out:
				await _x.delete()
	except:
		pass
	if 'buttons' not in kw or not kw.get('buttons'):
		kw['buttons']=[[Button.inline("‹ Main Menu ›","menu")]]
	r=await event.respond(msg,**kw)
	try:
		_LAST[event.chat_id]=r
	except:
		pass
	return r

@bot.on(events.CallbackQuery(data=b'gdomain'))
async def gdom_info(event):
	async def gdom_info_(event):
		await _rp(event,f"""
━━━━━━━━━━━━━━━━━━━━━━━
**🔥 GANTI DOMAIN 🔥**
━━━━━━━━━━━━━━━━━━━━━━━
» Ganti domain VPS + sertifikat SSL baru + semua layanan jalan ulang otomatis.

» **Syarat:** DNS A record domain baru harus udah diarahkan ke IP VPS ini di Cloudflare (DNS only / awan abu-abu).

» **Cara pakai:** ketik di chat ini:
`gdomain domainbaru.com`
━━━━━━━━━━━━━━━━━━━━━━━
""")
	sender = await event.get_sender()
	a = valid(str(sender.id))
	if a == "true":
		await gdom_info_(event)
	else:
		await event.answer("Access Denied",alert=True)

@bot.on(events.NewMessage(pattern=r'^/?gdomain\s+(\S+)\s*$'))
async def gdom_run(event):
	sender = await event.get_sender()
	a = valid(str(sender.id))
	if a != "true":
		return
	newdom = event.pattern_match.group(1).strip()
	await _rp(event,f"⏳ **GANTI DOMAIN ke {newdom} ...**\nTunggu 1-2 menit, jangan tutup chat ya.")
	import subprocess,shlex
	try:
		out = subprocess.run(["/usr/bin/ganti-domain",newdom],capture_output=True,text=True,timeout=240)
		res = (out.stdout+out.stderr).strip()[-1500:]
	except Exception as e:
		res = f"ERROR: {e}"
	await _rp(event,f"```\n{res}\n```",parse_mode="md")
