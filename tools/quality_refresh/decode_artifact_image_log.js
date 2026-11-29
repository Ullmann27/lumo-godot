/* Read-only decoder for LUMO_IMAGE_REVIEW_V1 log records.
 * No network, filesystem, image conversion or implicit display.
 * Evaluate this file and call decodeArtifactImageLog(logText, expected).
 */
function lumoSha256(bytes) {
  const k = new Uint32Array([
    0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
    0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
    0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
    0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
    0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
    0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
    0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
    0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
  ]);
  const h = new Uint32Array([0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19]);
  const padded = new Uint8Array(Math.ceil((bytes.length + 9) / 64) * 64);
  padded.set(bytes); padded[bytes.length] = 0x80;
  const dv = new DataView(padded.buffer);
  const bits = bytes.length * 8;
  dv.setUint32(padded.length - 8, Math.floor(bits / 4294967296), false);
  dv.setUint32(padded.length - 4, bits >>> 0, false);
  const w = new Uint32Array(64);
  const r = (x,n) => (x >>> n) | (x << (32 - n));
  for (let at = 0; at < padded.length; at += 64) {
    for (let i = 0; i < 16; i++) w[i] = dv.getUint32(at + i * 4, false);
    for (let i = 16; i < 64; i++) {
      const x=w[i-15], y=w[i-2];
      w[i] = (w[i-16] + (r(x,7)^r(x,18)^(x>>>3)) + w[i-7] + (r(y,17)^r(y,19)^(y>>>10))) >>> 0;
    }
    let [a,b,c,d,e,f,g,hh] = h;
    for (let i=0;i<64;i++) {
      const t1=(hh+(r(e,6)^r(e,11)^r(e,25))+((e&f)^((~e)&g))+k[i]+w[i])>>>0;
      const t2=((r(a,2)^r(a,13)^r(a,22))+((a&b)^(a&c)^(b&c)))>>>0;
      hh=g;g=f;f=e;e=(d+t1)>>>0;d=c;c=b;b=a;a=(t1+t2)>>>0;
    }
    [a,b,c,d,e,f,g,hh].forEach((v,i)=>{h[i]=(h[i]+v)>>>0;});
  }
  return Array.from(h, x=>x.toString(16).padStart(8,"0")).join("");
}

function lumoDecodeBase64(text) {
  if (typeof text !== "string" || text.length % 4 !== 0 ||
      !/^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/.test(text))
    throw new Error("Noncanonical Base64 payload");
  const alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
  const padding=text.endsWith("==")?2:text.endsWith("=")?1:0;
  const bytes=new Uint8Array(text.length/4*3-padding);
  let pos=0;
  for(let i=0;i<text.length;i+=4) {
    const a=alphabet.indexOf(text[i]),b=alphabet.indexOf(text[i+1]);
    const c=text[i+2]==="="?0:alphabet.indexOf(text[i+2]);
    const d=text[i+3]==="="?0:alphabet.indexOf(text[i+3]);
    const value=(a<<18)|(b<<12)|(c<<6)|d;
    if(pos<bytes.length)bytes[pos++]=(value>>>16)&255;
    if(pos<bytes.length)bytes[pos++]=(value>>>8)&255;
    if(pos<bytes.length)bytes[pos++]=value&255;
    if(i===text.length-4 && ((padding===2 && (b&15)!==0)||(padding===1 && (c&3)!==0)))
      throw new Error("Noncanonical Base64 padding bits");
  }
  return bytes;
}

function decodeArtifactImageLog(logText, expected) {
  const check=(condition,message)=>{if(!condition)throw new Error(message);};
  check(typeof logText==="string" && logText.length<=5*1024*1024,"Missing or oversized job log");
  check(expected && Number.isSafeInteger(expected.sourceRunId) && Number.isSafeInteger(expected.artifactId)
    && /^[0-9a-f]{40}$/.test(expected.sourceHeadSha) && typeof expected.motif==="string",
    "Explicit expected run, full source SHA, artifact ID and motif are required");
  const prefix="LUMO_IMAGE_REVIEW_V1 ";
  const records=[];
  for(const line of logText.split(/\r?\n/)) {
    const clean=line.replace(/^\uFEFF/,"");
    const at=clean.indexOf(prefix);
    if(at<0)continue;
    const timestamp=clean.slice(0,at);
    if(timestamp && !/^\d{4}-\d{2}-\d{2}T[\d:.]+Z\s+$/.test(timestamp))continue;
    records.push(JSON.parse(clean.slice(at+prefix.length)));
  }
  check(records.length>0,"No relay records in this job log");
  check(!records.some(x=>x.kind==="ERROR"),"Relay job reported an error");
  const one=(kind)=>{const rows=records.filter(x=>x.kind===kind);check(rows.length===1,"Missing or duplicate "+kind);return rows[0];};
  const provenance=one("PROVENANCE"), complete=one("REVIEW_COMPLETE");
  const transfer=expected.sourceRunId+":"+expected.artifactId+":"+expected.motif;
  const checkIdentity=(row)=>{
    check(row.transfer_id===transfer && row.repository==="Ullmann27/lumo-godot"
      && row.source_run_id===expected.sourceRunId && row.source_head_sha===expected.sourceHeadSha
      && row.artifact_id===expected.artifactId && row.motif===expected.motif,"Source identity mismatch");
    if(expected.manifestSha256)check(row.manifest_sha256===expected.manifestSha256,"Selection manifest mismatch");
    if(expected.selectionCommit)check(row.selection_commit===expected.selectionCommit,"Review commit mismatch");
  };
  checkIdentity(provenance);checkIdentity(complete);
  check(records[0]===provenance&&records[records.length-1]===complete,"Incomplete transfer boundaries");
  check(Number.isSafeInteger(provenance.source_run_attempt)&&provenance.source_run_attempt>0,"Missing source attempt");
  if(expected.sourceRunAttempt)check(provenance.source_run_attempt===expected.sourceRunAttempt,"Source attempt mismatch");
  if(expected.pngPath)check(provenance.png_path===expected.pngPath,"Unexpected selected PNG path");
  if(expected.artifactName)check(provenance.artifact_name===expected.artifactName,"Artifact name mismatch");
  check(complete.transport_complete===true && complete.visual_acceptance===false
    && complete.gameplay_acceptance===false,"Incomplete or misclassified transfer");
  check(/^[0-9a-f]{64}$/.test(provenance.artifact_zip_sha256),"Missing verified original ZIP digest");
  const read=(kind,maximum)=>{
    const begins=records.filter(x=>x.kind==="FILE_BEGIN"&&x.file_kind===kind);
    const ends=records.filter(x=>x.kind==="FILE_END"&&x.file_kind===kind);
    const chunks=records.filter(x=>x.kind==="FILE_CHUNK"&&x.file_kind===kind);
    check(begins.length===1 && ends.length===1,"Missing or duplicate file boundaries");
    const begin=begins[0],end=ends[0];checkIdentity(begin);
    check(end.transfer_id===transfer,"Wrong file end identity");
    check(Number.isInteger(begin.bytes)&&begin.bytes>0&&begin.bytes<=maximum,"Invalid file byte budget");
    check(begin.chunk_bytes===3072 && begin.chunk_count===Math.ceil(begin.bytes/3072)
      && chunks.length===begin.chunk_count,"Missing or invalid chunk count");
    check(end.bytes===begin.bytes&&end.sha256===begin.sha256&&end.chunk_count===chunks.length,"Mismatched file end");
    const bytes=new Uint8Array(begin.bytes);let pos=0;let encoded="";
    chunks.forEach((chunk,index)=>{
      check(chunk.transfer_id===transfer&&chunk.seq===index,"Duplicate, missing or reordered chunk");
      check(typeof chunk.base64==="string"&&chunk.base64.length<=4096,"Oversized chunk text");
      const raw=lumoDecodeBase64(chunk.base64);
      const expectedSize=Math.min(3072,begin.bytes-pos);
      check(raw.length===expectedSize&&chunk.bytes===expectedSize,"Invalid chunk length");
      check(lumoSha256(raw)===chunk.sha256,"Chunk SHA256 mismatch");
      bytes.set(raw,pos);pos+=raw.length;encoded+=chunk.base64;
    });
    check(pos===begin.bytes&&lumoSha256(bytes)===begin.sha256,"Whole file SHA256 mismatch");
    return {bytes,base64:encoded,sha256:begin.sha256,path:begin.path};
  };
  const png=read("png",2*1024*1024),meta=read("frame_json",128*1024);
  check(records.filter(x=>x.kind==="FILE_BEGIN").length===2
    && records.filter(x=>x.kind==="FILE_END").length===2,"Unexpected extra file");
  const allowedKinds=new Set(["PROVENANCE","FILE_BEGIN","FILE_CHUNK","FILE_END","REVIEW_COMPLETE"]);
  check(records.every(x=>allowedKinds.has(x.kind)),"Unexpected relay record");
  check(records.filter(x=>x.kind.startsWith("FILE_")).every(x=>["png","frame_json"].includes(x.file_kind)),"Unexpected file kind");
  check(records.every(x=>x.transfer_id===transfer),"Mixed transfer records");
  check(png.path===provenance.png_path&&meta.path===provenance.frame_json_path
    && meta.path===png.path.slice(0,-4)+"_frame.json","Original file path pairing mismatch");
  check(png.bytes.length>=33&&[137,80,78,71,13,10,26,10].every((v,i)=>png.bytes[i]===v),"Bad PNG header");
  const view=new DataView(png.bytes.buffer,png.bytes.byteOffset,png.bytes.byteLength);
  const pixels=[view.getUint32(16,false),view.getUint32(20,false)];
  check(JSON.stringify(pixels)===JSON.stringify(provenance.pixels),"PNG/manifest dimensions mismatch");
  const text=typeof TextDecoder!=="undefined"
    ?new TextDecoder("utf-8",{fatal:true}).decode(meta.bytes)
    :decodeURIComponent(Array.from(meta.bytes,x=>"%"+x.toString(16).padStart(2,"0")).join(""));
  const frame=JSON.parse(text);
  check(frame.image===png.path.split("/").pop()&&frame.track===provenance.track
    && JSON.stringify(frame.pixels)===JSON.stringify(pixels),"Original frame JSON does not match PNG");
  return {image_url:"data:image/png;base64,"+png.base64,frame,provenance,
    png_sha256:png.sha256,frame_json_sha256:meta.sha256};
}
