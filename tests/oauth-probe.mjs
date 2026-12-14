// Isolated PKCE lifecycle probe. No live registration, network listener or credentials.
import {createHash,randomBytes} from 'node:crypto';
export function probe(clientId,exchange,clock=Date.now){
 let pending,grant;
 const nonce=()=>randomBytes(32).toString('base64url');
 const redirect='http://localhost:43129/oauth/callback';
 function cancel(){pending=grant=undefined}
 return {
  cancel,
  start(){
   cancel();
   const state=nonce(),verifier=nonce();
   pending={state,verifier,expires:clock()+300000};
   return new URLSearchParams({client_id:clientId,response_type:'code',redirect_uri:redirect,state,scope:'asset:read asset:write',code_challenge_method:'S256',code_challenge:createHash('sha256').update(verifier).digest('base64url')})
  },
  async finish({state,code,error}){
   const attempt=pending;
   if(!attempt||state!==attempt.state||clock()>=attempt.expires)throw Error('Stale authorization');
   if(error||!code){cancel();return false}
   const ticket={};pending=ticket;
   const reply=await exchange({code,code_verifier:attempt.verifier,client_id:clientId,redirect_uri:redirect,grant_type:'authorization_code'});
   if(pending!==ticket)return false;
   pending=undefined;
   grant={creators:reply.allowedCreators,expires:clock()+reply.expires_in*1000};
   return true
  },
  permitted(owner){return !!grant&&clock()<grant.expires&&grant.creators.includes(owner)}
 }
}
