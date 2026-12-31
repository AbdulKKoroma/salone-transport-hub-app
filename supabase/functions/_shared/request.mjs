export function browserHeaders(origin, allowed) {
  const headers = {'Content-Type':'application/json','Cache-Control':'no-store','Vary':'Origin',
    'Access-Control-Allow-Headers':'authorization, apikey, x-client-info, content-type','Access-Control-Allow-Methods':'POST, OPTIONS'};
  if (!origin) return headers;
  if (origin !== allowed || !origin.startsWith('https://')) return null;
  return {...headers,'Access-Control-Allow-Origin':origin};
}
export async function boundedBody(request, limit) {
  const reader=request.body?.getReader();
  if (!reader) throw Error('Missing body');
  const chunks=[]; let size=0;
  while (true) {
    const {value,done}=await reader.read(); if(done)break;
    size+=value.length;
    if(size>limit){await reader.cancel();throw Error('Too large');}
    chunks.push(value);
  }
  const body=new Uint8Array(size); let offset=0;
  for(const chunk of chunks){body.set(chunk,offset);offset+=chunk.length;}
  return body;
}
