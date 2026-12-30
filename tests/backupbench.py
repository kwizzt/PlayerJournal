"""How large a backup gets with the real compression, and how long it takes: python tests/backupbench.py
A journal of a year, see journals.lua. This Lua is slower or faster than the game's, so take the times as a hint."""
import lupa.lua51 as lupa, os, zlib, base64, time
T=os.path.dirname(os.path.abspath(__file__)); D=os.path.dirname(T)
files=[l.strip() for l in open(D+'/PlayerJournal.toc') if l.strip().endswith('.lua')]
read=lambda f: open(f,encoding='latin-1').read() # bytes as they are
L=lupa.LuaRuntime(unpack_returned_tuples=True,encoding='latin-1'); L.execute(read(T+'/mock.lua')); G=L.globals()
G.FILES=L.table(*files); G.SRC=L.table(*[read(D+'/'+f) for f in files]); G.JOURNAL='year'
b=lambda s:s.encode('latin-1'); s=lambda x:x.decode('latin-1'); U=G.C_EncodingUtil
U.CompressString=lambda t,m:s(zlib.compress(b(t))); U.DecompressString=lambda t,m:s(zlib.decompress(b(t)))
U.EncodeBase64=lambda t:s(base64.b64encode(b(t))); U.DecodeBase64=lambda t:s(base64.b64decode(b(t)))
L.execute(read(T+'/journals.lua'))
def timed(what,code):
    t=time.time(); r=L.eval('(function() '+code+' end)()'); print(f'{what}: {(time.time()-t)*1000:.0f} ms',r if r is not None else ''); return r
L.execute('people = 0 for _ in pairs(NS.db.players) do people = people + 1 end'); print(G.people,'people,',L.eval('NS.CountEntries()'),'entries')
timed('copy','PARTS = NS.MakeBackup() local n = 0 for _, p in ipairs(PARTS) do n = n + #p end return n / 1024 .. " KB in " .. #PARTS .. " parts"')
timed('read what was pasted','FOUND = NS.ReadParts(table.concat(PARTS))')
timed('open and check','BACKUP = NS.OpenBackup(FOUND) return #BACKUP.rows .. " entries, " .. BACKUP.unreadable .. " unreadable"')
timed('import on top of itself','local r = NS.ImportBackup(BACKUP) return r.people .. " people, " .. r.entries .. " entries new"')
L.execute('PlayerJournalDB = nil W.events, W.timers = {}, {} Load("", FILES, SRC) Fire("PLAYER_LOGIN") BACKUP = NS.OpenBackup(FOUND)')
timed('import into an empty journal','local r = NS.ImportBackup(BACKUP) return r.people .. " people, " .. r.entries .. " entries new"')
