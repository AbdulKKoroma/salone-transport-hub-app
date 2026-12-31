const output=document.querySelector('#result');
const form=document.querySelector('form');
let hash=new URLSearchParams(location.hash.slice(1)).get('token_hash');
history.replaceState(null,'',location.pathname);
let access=null;
if(!hash || location.protocol!=='https:'){
  output.textContent='Open the newest reset link from your email over HTTPS.';form.hidden=true;
}
form.onsubmit=async event=>{
  event.preventDefault();
  const button=form.querySelector('button');button.disabled=true;
  try{
    const config=await (await fetch('./public-auth.json',{cache:'no-store'})).json();
    const url=new URL(config.url);
    if(url.protocol!=='https:' || !config.key.startsWith('sb_publishable_'))throw Error();
    const headers={apikey:config.key,'Content-Type':'application/json'};
    if(!access){
      const r=await fetch(new URL('/auth/v1/verify',url),{method:'POST',headers,redirect:'error',body:JSON.stringify({type:'recovery',token_hash:hash})});
      if(!r.ok)throw Error();access=(await r.json()).access_token;hash=null;
    }
    if(!access)throw Error();
    const password=form.querySelector('input').value;
    const r=await fetch(new URL('/auth/v1/user',url),{method:'PUT',redirect:'error',headers:{...headers,Authorization:'Bearer '+access},body:JSON.stringify({password})});
    if(!r.ok)throw Error();
    await fetch(new URL('/auth/v1/logout?scope=global',url),{method:'POST',redirect:'error',headers:{...headers,Authorization:'Bearer '+access}}).catch(()=>{});
    access=null;form.reset();form.hidden=true;output.textContent='Password updated. Return to Salone Hub and sign in.';
  }catch{output.textContent='Could not update your password. Check the password policy or request a fresh link.';}
  finally{button.disabled=false;}
};
