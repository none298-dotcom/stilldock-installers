import {constants,createCipheriv,createDecipheriv,createHash,createPrivateKey,createPublicKey,privateDecrypt,publicEncrypt,randomBytes} from 'node:crypto';
import {lstat,link,mkdtemp,readFile,rm,writeFile} from 'node:fs/promises';
import {dirname,join} from 'node:path';
import {pathToFileURL} from 'node:url';
const MAGIC=Buffer.from('SDR2E001'), MAX_PACKAGE=300*1024*1024;
const must=(ok,error)=>{if(!ok)throw new Error(error);};
const digest=b=>createHash('sha256').update(b).digest('hex');
async function regular(path,max){
 const facts=await lstat(path);
 must(facts.isFile()&&!facts.isSymbolicLink()&&facts.size>0&&facts.size<=max,'Wrong or oversized exact file.');
 return readFile(path);
}
async function fresh(path,bytes){
 const scratch=await mkdtemp(join(dirname(path),'.sd-review-'));
 try {const tmp=join(scratch,'bytes');await writeFile(tmp,bytes,{flag:'wx',mode:0o600});await link(tmp,path);}
 finally {await rm(scratch,{recursive:true,force:true});}
}
function pubPin(pub){
 must(pub.asymmetricKeyType==='rsa'&&pub.asymmetricKeyDetails.modulusLength>=3072,'Expected RSA-3072+ public recipient.');
 return digest(pub.export({type:'spki',format:'der'}));
}
function pins(p){
 must(/^[a-f0-9]{64}$/.test(p.installer)&&/^[a-f0-9]{64}$/.test(p.recipient)&&Number.isSafeInteger(p.sourceArtifact)&&p.sourceArtifact>0,'Missing exact pins.');
}
function metadata(p,nonce,wrapped){
 return Buffer.from(JSON.stringify({purpose:'stilldock-ms-review-only',artifact:p.sourceArtifact,installer:p.installer,recipient:p.recipient,nonce:nonce.toString('base64'),wrapped:wrapped.toString('base64')}));
}
export async function seal(input,pubPath,target,p){
 pins(p);const pub=createPublicKey(await regular(pubPath,16384));must(pubPin(pub)===p.recipient,'Wrong public recipient.');
 const raw=await regular(input,MAX_PACKAGE);must(digest(raw)===p.installer,'Wrong exact signed installer hash.');
 const key=randomBytes(32), nonce=randomBytes(12);
 try{
  const wrapped=publicEncrypt({key:pub,padding:constants.RSA_PKCS1_OAEP_PADDING,oaepHash:'sha256'},key);
  const header=metadata(p,nonce,wrapped), bytes=Buffer.alloc(4);bytes.writeUInt32BE(header.length);
  const cipher=createCipheriv('aes-256-gcm',key,nonce,{authTagLength:16});cipher.setAAD(header);
  await fresh(target,Buffer.concat([MAGIC,bytes,header,cipher.update(raw),cipher.final(),cipher.getAuthTag()]));
 }finally{key.fill(0);raw.fill(0);}
}
export async function unseal(input,privatePath,target,p){
 pins(p);const pem=await regular(privatePath,16384);let priv;
 try{priv=createPrivateKey(pem);}finally{pem.fill(0);}
 must(pubPin(createPublicKey(priv))===p.recipient,'Wrong private recipient.');
 const envelope=await regular(input,MAX_PACKAGE+4096);
 must(envelope.length>50&&envelope.subarray(0,8).equals(MAGIC),'Not exact Stage H envelope.');
 const n=envelope.readUInt32BE(8);
 must(n>32&&n<=2048&&envelope.length>12+n+16,'Bad envelope size.');
 const header=envelope.subarray(12,12+n), h=JSON.parse(header.toString('utf8'));
 const nonce=Buffer.from(h.nonce,'base64'), wrapped=Buffer.from(h.wrapped,'base64');
 must(nonce.length===12&&header.equals(metadata(p,nonce,wrapped)),'Wrong package, recipient, or exact provenance.');
 const key=privateDecrypt({key:priv,padding:constants.RSA_PKCS1_OAEP_PADDING,oaepHash:'sha256'},wrapped);
 try{
  must(key.length===32,'Invalid envelope key.');
  const cipher=createDecipheriv('aes-256-gcm',key,nonce,{authTagLength:16});
  cipher.setAAD(header);cipher.setAuthTag(envelope.subarray(-16));
  const raw=Buffer.concat([cipher.update(envelope.subarray(12+n,-16)),cipher.final()]);
  try{must(digest(raw)===p.installer,'Decrypted hash mismatch.');await fresh(target,raw);}
  finally{raw.fill(0);}
 }finally{key.fill(0);}
}
if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){
 const [mode,input,key,target,installer,recipient,artifact]=process.argv.slice(2);
 must(mode==='seal'||mode==='unseal','Choose seal or unseal.');
 await (mode==='seal'?seal:unseal)(input,key,target,{installer,recipient,sourceArtifact:Number(artifact)});
 console.log('Exact Stage H transfer checks passed.');
}
