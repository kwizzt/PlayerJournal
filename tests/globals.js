const lp=require('luaparse'),fs=require('fs'),{execSync}=require('child_process');
const dir=process.argv[2]; const G={},M={};
for(const f of fs.readdirSync(dir).filter(f=>f.endsWith('.lua'))){
 const ast=lp.parse(fs.readFileSync(dir+'/'+f,'utf8'),{scope:true,luaVersion:'5.1',encodingMode:'none'});
 (function w(n){if(!n||typeof n!='object')return;if(Array.isArray(n))return n.forEach(w);
  if(n.type=='Identifier'&&n.isLocal===false)(G[n.name]??=new Set()).add(f);
  if(n.type=='MemberExpression'&&n.indexer==':')(M[n.identifier.name]??=new Set()).add(f);
  Object.values(n).forEach(w);})(ast);
}
const src='/tmp/src/ui/Interface/AddOns';
const has=(w)=>{try{execSync(`grep -rqw --include=*.lua --include=*.xml -- '${w}' ${src}`);return true}catch{return false}};
console.log('globals not in game source:',Object.keys(G).filter(g=>!has(g)).join(' '));
console.log('methods not in game source:',Object.keys(M).filter(g=>!has(g)).join(' '));
