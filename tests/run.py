import lupa.lua51 as lupa, os, sys, time
T=os.path.dirname(os.path.abspath(__file__)); D=os.path.dirname(T)
files=[l.strip() for l in open(D+'/PlayerJournal.toc') if l.strip().endswith('.lua')]
def fresh():
    L=lupa.LuaRuntime(unpack_returned_tuples=True); L.execute(open(T+'/mock.lua').read())
    L.globals().FILES=L.table(*files); L.globals().SRC=L.table(*[open(D+'/'+f).read() for f in files]); return L
for f in sys.argv[1:] or ('tests.lua','tests2.lua','tests3.lua','tests4.lua','tests5.lua','tests6.lua','tests7.lua','tests8.lua','tests9.lua','tests10.lua','tests11.lua','tests12.lua','tests13.lua','tests14.lua','tests15.lua','tests16.lua','tests17.lua','tests18.lua','tests19.lua','tests20.lua','tests21.lua','tests22.lua'): L=fresh(); L.execute(open(T+'/'+f).read())
