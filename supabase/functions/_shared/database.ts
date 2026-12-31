/** Supabase Auth verifies the supplied user token. PostgREST RPCs run only on the server. */
export function serverDatabase(url:string,serviceKey:string) {
  const origin=new URL(url);
  if(origin.protocol!=='https:' && origin.hostname!=='localhost' && origin.hostname!=='127.0.0.1')throw Error('Invalid Supabase host');
  async function request(path:string,token:string,body?:unknown){
    const res=await fetch(new URL(path,origin),{method:body===undefined?'GET':'POST',redirect:'error',
      headers:{apikey:serviceKey,Authorization:'Bearer '+token,'Content-Type':'application/json'},
      body:body===undefined?undefined:JSON.stringify(body),signal:AbortSignal.timeout(10000)});
    if(!res.ok)throw Error('Database request unavailable');
    const text=await res.text();return text?JSON.parse(text):null;
  }
  return {
    async owner(jwt:string):Promise<string|null>{
      try{const user=await request('/auth/v1/user',jwt);return typeof user?.id==='string'?user.id:null;}catch{return null;}
    },
    rpc:(name:string,args:Record<string,unknown>)=>request('/rest/v1/rpc/'+name,serviceKey,args)
  };
}
