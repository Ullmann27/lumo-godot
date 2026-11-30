function gunzip64(base64) {
 const alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
 const clean=base64.replace(/\s/g,"");if(clean.length%4)throw Error("Invalid base64 length");
 const padding=clean.endsWith("==")?2:clean.endsWith("=")?1:0;
 const input=new Uint8Array(clean.length/4*3-padding);let count=0;
 for(let i=0;i<clean.length;i+=4){let word=0;for(let j=0;j<4;j++){const c=clean[i+j],v=c==="="?0:alphabet.indexOf(c);if(v<0)throw Error("Invalid base64");word=word*64+v;}for(let j=0;j<3&&count<input.length;j++)input[count++]=(word>>>(16-8*j))&255;}
 const u32=(i)=>(input[i]|input[i+1]<<8|input[i+2]<<16|input[i+3]<<24)>>>0;
 if(input.length<18||input[0]!==31||input[1]!==139||input[2]!==8||input[3]!==0)throw Error("Only the recorded simple gzip header is supported");
 const expected=u32(input.length-4),expectedCrc=u32(input.length-8);if(expected>20000000)throw Error("Evidence size exceeds limit");
 const output=new Uint8Array(expected);let op=0,pos=10,bits=0,value=0;
 function read(n){if(n===0)return 0;while(bits<n){if(pos>=input.length-8)throw Error("Truncated deflate");value|=input[pos++]<<bits;bits+=8;}const out=value&((1<<n)-1);value>>>=n;bits-=n;return out;}
 function table(lengths){const counts=new Array(16).fill(0),next=new Array(16).fill(0),maps=Array.from({length:16},()=>new Map());for(const l of lengths){if(l<0||l>15)throw Error("Invalid code length");if(l)counts[l]++;}let code=0;for(let n=1;n<=15;n++){code=(code+counts[n-1])*2;next[n]=code;if(code+counts[n]>(1<<n))throw Error("Oversubscribed Huffman table");}for(let s=0;s<lengths.length;s++){let n=lengths[s];if(!n)continue;let x=next[n]++,rev=0;for(let b=0;b<n;b++){rev=(rev<<1)|(x&1);x>>>=1;}maps[n].set(rev,s);}return maps;}
 function symbol(t){let code=0;for(let n=1;n<=15;n++){code|=read(1)<<(n-1);if(t[n].has(code))return t[n].get(code);}throw Error("Invalid Huffman code");}
 const lengthBase=[3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258];
 const lengthBits=[0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0];
 const distBase=[1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577];
 const distBits=[0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13];
 let final=false;
 while(!final){final=!!read(1);const type=read(2);
  if(type===0){bits=0;value=0;const len=read(16),inv=read(16);if((len^65535)!==inv)throw Error("Stored block length mismatch");for(let i=0;i<len;i++){if(op>=expected)throw Error("Output overflow");output[op++]=read(8);}continue;}
  let lit,dist;
  if(type===1){lit=table(Array.from({length:288},(_,i)=>i<144?8:i<256?9:i<280?7:8));dist=table(new Array(32).fill(5));}
  else if(type===2){const hlit=read(5)+257,hdist=read(5)+1,hclen=read(4)+4;if(hlit>286)throw Error("Invalid literal count");
   const order=[16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15],cl=new Array(19).fill(0);for(let i=0;i<hclen;i++)cl[order[i]]=read(3);
   const ct=table(cl),lengths=[];while(lengths.length<hlit+hdist){const s=symbol(ct);if(s<16)lengths.push(s);else{let n,v;if(s===16){if(!lengths.length)throw Error("Missing repeated code length");n=read(2)+3;v=lengths.at(-1);}else if(s===17){n=read(3)+3;v=0;}else if(s===18){n=read(7)+11;v=0;}else throw Error("Invalid repeat");if(lengths.length+n>hlit+hdist)throw Error("Repeated lengths overflow");for(let i=0;i<n;i++)lengths.push(v);}}
   if(!lengths[256])throw Error("Missing end code");lit=table(lengths.slice(0,hlit));dist=table(lengths.slice(hlit));}
  else throw Error("Reserved deflate block");
  while(true){const s=symbol(lit);if(s<256){if(op>=expected)throw Error("Output overflow");output[op++]=s;}else if(s===256)break;else{const n=s-257;if(n<0||n>=lengthBase.length)throw Error("Invalid length");const len=lengthBase[n]+read(lengthBits[n]),d=symbol(dist);if(d>=distBase.length)throw Error("Invalid distance");const distance=distBase[d]+read(distBits[d]);if(distance>op||op+len>expected)throw Error("Invalid copy");for(let i=0;i<len;i++){output[op]=output[op-distance];op++;}}}
 }
 if(op!==expected)throw Error("Uncompressed size mismatch");
 let crc=0xffffffff;for(const b of output){crc^=b;for(let i=0;i<8;i++)crc=(crc>>>1)^((crc&1)?0xedb88320:0);}crc=(crc^0xffffffff)>>>0;if(crc!==expectedCrc)throw Error("Gzip CRC mismatch");
 if(output.some(b=>b>127))throw Error("This evidence reader expects ASCII JSON");
 let text="";for(let i=0;i<output.length;i+=8192)text+=String.fromCharCode(...output.subarray(i,i+8192));
 return {text,bytes:op,crc32:crc.toString(16).padStart(8,"0")};
}
