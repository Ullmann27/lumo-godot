/* Read-only decoder for LUMO_FILE_REVIEW_V1 log records.
 * No network, filesystem, image conversion or implicit display.
 * Evaluate this file and call decodeArtifactFileLog(logText, expected).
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


function decodeArtifactFileLog(logText, expected) {
  const check=(ok,message)=>{if(!ok)throw new Error(message);};
  check(typeof logText==="string" && logText.length<=5*1024*1024,"Missing or oversized relay log");
  check(expected && Number.isSafeInteger(expected.sourceRunId) && Number.isSafeInteger(expected.artifactId)
    && /^[0-9a-f]{40}$/.test(expected.sourceHeadSha) && typeof expected.fileKey==="string"
    && typeof expected.memberPath==="string" && /^[0-9a-f]{64}$/.test(expected.archiveSha256),
    "Explicit pinned source and exact member are required");
  const prefix="LUMO_FILE_REVIEW_V1 ";
  const records=[];
  for(const line of logText.split(/\r?\n/)) {
    const clean=line.replace(/^\uFEFF/,"");
    const at=clean.indexOf(prefix);if(at<0)continue;
    const stamp=clean.slice(0,at);
    if(stamp && !/^\d{4}-\d{2}-\d{2}T[\d:.]+Z\s+$/.test(stamp))continue;
    records.push(JSON.parse(clean.slice(at+prefix.length)));
  }
  check(records.length>=4 && !records.some(x=>x.kind==="ERROR"),"Missing or failed file relay");
  const one=kind=>{const matches=records.filter(x=>x.kind===kind);check(matches.length===1,"Missing or duplicate "+kind);return matches[0];};
  const provenance=one("PROVENANCE"),begin=one("FILE_BEGIN"),end=one("FILE_END");
  const transfer=expected.sourceRunId+":"+expected.artifactId+":"+expected.fileKey;
  function identity(row) {
    check(row.transfer_id===transfer && row.repository==="Ullmann27/lumo-godot"
      && row.source_run_id===expected.sourceRunId && row.source_head_sha===expected.sourceHeadSha
      && row.artifact_id===expected.artifactId && row.file_key===expected.fileKey
      && row.member_path===expected.memberPath && row.artifact_zip_sha256===expected.archiveSha256,
      "Original source identity mismatch");
    if(expected.sourceRunAttempt)check(row.source_run_attempt===expected.sourceRunAttempt,"Wrong source attempt");
    if(expected.selectionCommit)check(row.selection_commit===expected.selectionCommit,"Wrong selection commit");
  }
  identity(provenance);identity(begin);identity(end);
  check(records[0]===provenance && records[1]===begin && records[records.length-1]===end,"Incomplete file boundaries");
  check(records.every(x=>["PROVENANCE","FILE_BEGIN","FILE_CHUNK","FILE_END"].includes(x.kind)),"Unexpected relay record");
  check(Number.isInteger(begin.bytes) && begin.bytes>0 && begin.bytes<=16*1024*1024
    && Number.isInteger(begin.part_index) && begin.part_index>=0 && Number.isInteger(begin.part_count)
    && begin.part_count===Math.ceil(begin.bytes/(1536*1024)) && begin.part_index<begin.part_count,
    "Invalid file/part size");
  if(expected.partIndex!==undefined)check(begin.part_index===expected.partIndex,"Unexpected part");
  check(begin.part_offset===begin.part_index*1536*1024
    && begin.part_bytes===Math.min(1536*1024,begin.bytes-begin.part_offset),"Invalid part range");
  check(begin.chunk_bytes===3072 && begin.chunk_count===Math.ceil(begin.part_bytes/3072),"Invalid chunk budget");
  check(end.transport_part_complete===true && end.transport_file_complete===(begin.part_count===1)
    && end.gameplay_acceptance===false && end.visual_acceptance===false && end.device_measurement===false,
    "Incorrectly classified transport");
  for(const key of ["bytes","sha256","part_index","part_count","part_bytes","part_sha256","chunk_count"])
    check(begin[key]===end[key],"File end mismatch: "+key);
  check(/^[0-9a-f]{64}$/.test(begin.sha256)&&/^[0-9a-f]{64}$/.test(begin.part_sha256),"Missing digest");
  const chunks=records.filter(x=>x.kind==="FILE_CHUNK");
  check(chunks.length===begin.chunk_count,"Incomplete chunks");
  const bytes=new Uint8Array(begin.part_bytes);let offset=0,encoded="";
  chunks.forEach((chunk,index)=>{
    check(chunk.transfer_id===transfer && chunk.part_index===begin.part_index && chunk.seq===index,
      "Missing, duplicate or reordered chunk");
    const data=lumoDecodeBase64(chunk.base64);
    check(data.length===Math.min(3072,bytes.length-offset)&&chunk.bytes===data.length,"Wrong chunk size");
    check(lumoSha256(data)===chunk.sha256,"Chunk digest mismatch");
    bytes.set(data,offset);offset+=data.length;encoded+=chunk.base64;
  });
  check(offset===bytes.length && lumoSha256(bytes)===begin.part_sha256,"Part digest mismatch");
  const result={provenance,metadata:begin,base64:encoded,complete:begin.part_count===1};
  if(!result.complete)return result;
  check(lumoSha256(bytes)===begin.sha256,"Whole-file digest mismatch");
  if(begin.mime_type==="image/png") {
    check(bytes.length>=33 && [137,80,78,71,13,10,26,10].every((v,i)=>bytes[i]===v),"Invalid PNG");
    const view=new DataView(bytes.buffer,bytes.byteOffset,bytes.byteLength);
    check(JSON.stringify([view.getUint32(16,false),view.getUint32(20,false)])===JSON.stringify(begin.pixels),"PNG dimensions mismatch");
    result.image_url="data:image/png;base64,"+encoded;
  } else {
    check(begin.mime_type==="application/json","Unexpected file type");
    result.text=typeof TextDecoder!=="undefined"?new TextDecoder("utf-8",{fatal:true}).decode(bytes)
      :decodeURIComponent(Array.from(bytes,x=>"%"+x.toString(16).padStart(2,"0")).join(""));
    result.value=JSON.parse(result.text);
  }
  return result;
}

/* Join independently verified original file parts. Selection commits may differ:
 * each log is verified against its own explicit selection commit before joining.
 * Original source, member identity, every part hash and the full file hash agree.
 */
function joinArtifactFileParts(parts) {
  const check=(ok,message)=>{if(!ok)throw new Error(message);};
  check(Array.isArray(parts)&&parts.length>0,"No verified file parts");
  const ordered=parts.slice().sort((a,b)=>a.metadata.part_index-b.metadata.part_index);
  const first=ordered[0],meta=first.metadata;
  check(meta&&Number.isInteger(meta.bytes)&&meta.bytes>0&&meta.bytes<=16*1024*1024,
    "Invalid whole-file size");
  check(meta.part_count===Math.ceil(meta.bytes/(1536*1024))&&ordered.length===meta.part_count,
    "Incomplete whole-file parts");
  const identityKeys=["repository","source_run_id","source_run_attempt","source_head_sha",
    "artifact_id","artifact_name","artifact_zip_sha256","file_key","member_path",
    "bytes","sha256","mime_type","part_count"];
  const bytes=new Uint8Array(meta.bytes);
  let offset=0,encoded="";
  for(let index=0;index<ordered.length;index++) {
    const part=ordered[index],row=part.metadata;
    for(const key of identityKeys)check(row[key]===meta[key],"Part identity mismatch: "+key);
    check(row.part_index===index&&row.part_offset===offset,"Missing or duplicate file part");
    const data=lumoDecodeBase64(part.base64);
    check(data.length===row.part_bytes&&data.length===Math.min(1536*1024,meta.bytes-offset),
      "Wrong file part size");
    check(lumoSha256(data)===row.part_sha256,"File part digest mismatch");
    if(index<ordered.length-1)check(!part.base64.includes("="),"Unexpected intermediate padding");
    bytes.set(data,offset);offset+=data.length;encoded+=part.base64;
  }
  check(offset===meta.bytes&&lumoSha256(bytes)===meta.sha256,"Whole-file digest mismatch");
  const result={provenance:first.provenance,metadata:meta,
    selection_commits:[...new Set(ordered.map(x=>x.metadata.selection_commit))],
    part_metadata:ordered.map(x=>x.metadata),base64:encoded,complete:true};
  if(meta.mime_type==="image/png") {
    check(bytes.length>=33&&[137,80,78,71,13,10,26,10].every((v,i)=>bytes[i]===v),"Invalid PNG");
    const view=new DataView(bytes.buffer,bytes.byteOffset,bytes.byteLength);
    check(JSON.stringify([view.getUint32(16,false),view.getUint32(20,false)])===JSON.stringify(meta.pixels),
      "PNG dimensions mismatch");
    result.image_url="data:image/png;base64,"+encoded;
  } else {
    check(meta.mime_type==="application/json","Unexpected file type");
    result.text=typeof TextDecoder!=="undefined"?new TextDecoder("utf-8",{fatal:true}).decode(bytes)
      :decodeURIComponent(Array.from(bytes,x=>"%"+x.toString(16).padStart(2,"0")).join(""));
    result.value=JSON.parse(result.text);
  }
  return result;
}
