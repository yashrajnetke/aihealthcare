import {initializeApp} from 'https://www.gstatic.com/firebasejs/11.10.0/firebase-app.js';
import {getAuth,GoogleAuthProvider,signInWithPopup,signInWithEmailAndPassword,createUserWithEmailAndPassword,sendEmailVerification,onAuthStateChanged,signOut,browserSessionPersistence,setPersistence} from 'https://www.gstatic.com/firebasejs/11.10.0/firebase-auth.js';
import {getFunctions,httpsCallable} from 'https://www.gstatic.com/firebasejs/11.10.0/firebase-functions.js';
import {getFirestore,collection,getDocsFromServer} from 'https://www.gstatic.com/firebasejs/11.10.0/firebase-firestore.js';
const el=id=>document.getElementById(id);
let auth,db,fns,session=0,signupPending=false;
const signupGuidance=Object.freeze({
 donor:'Create a personal account to manage your own donation activity and appointments.',
 'blood-bank':'Create an account and verify your email. Facility access stays unavailable until your administrator assigns your verified account to a blood bank. This does not send an access request.',
});
function closeSignup(){
 el('signupPanel').hidden=true;el('signupForm').reset();el('signupDetails').hidden=true;
 el('signupGuide').textContent='';
}
function openSignup(){
 closeSignup();el('signupEmail').value=el('email').value.trim();el('password').value='';
 el('login').hidden=true;el('signupPanel').hidden=false;el('signupTitle').focus();
}
function wireSignup(){
 on('signup',openSignup);
 on('signupBack',()=>{closeSignup();el('login').hidden=false;el('signup').focus();});
 el('signupForm').addEventListener('change',e=>{
   if(e.target.name!=='signup-intent')return;
   const value=e.target.value;
   if(!Object.hasOwn(signupGuidance,value))return;
   el('signupGuide').textContent=signupGuidance[value];el('signupDetails').hidden=false;
 });
 on('signupForm',async()=>{
   if(signupPending||el('signupPanel').hidden||auth.currentUser)return;
   const intent=el('signupForm').querySelector('input[name="signup-intent"]:checked')?.value;
   if(!Object.hasOwn(signupGuidance,intent))return;
   signupPending=true;el('signupSubmit').disabled=true;el('signupBack').disabled=true;
   try{
     // Intent affects guidance only. Never persist it or use it for authorization.
     const credential=await createUserWithEmailAndPassword(auth,el('signupEmail').value.trim(),el('signupPassword').value);
     try{await sendEmailVerification(credential.user);if(auth.currentUser?.uid===credential.user.uid)status('Check your email for verification.');}
     catch{if(auth.currentUser?.uid===credential.user.uid)status('Account created. Use Send verification email to try again.');}
   }finally{signupPending=false;el('signupSubmit').disabled=false;el('signupBack').disabled=false;}
 },'submit');
}
const status=t=>{el('status').textContent=t;};
function reset(){for(const id of ['records','badges','slots','bookings','staffBookings','hospital','identity'])el(id).replaceChildren();el('password').value='';}
function render(id,text){const n=document.createElement('article');n.textContent=text;el(id).append(n);return n;}
async function call(name,data={}){const before=session;const r=await httpsCallable(fns,name)(data);if(before!==session)throw Error('Session changed');return r.data;}
function action(parent,title,fn){
 const button=document.createElement('button');button.textContent=title;parent.append(' ',button);
 button.onclick=async()=>{button.disabled=true;try{await fn();}catch{status('Action could not be confirmed. Refresh your account or contact the facility.');}finally{button.disabled=false;}};
}
function on(id,fn,event='click'){el(id).addEventListener(event,async e=>{e.preventDefault();try{await fn();}catch{status('Could not complete the action. Check your account, authorization and connection.');}});}
const date=ms=>new Date(ms).toLocaleString();
async function bookings(provider){
 const target=provider?'staffBookings':'bookings', data=await call('listAppointmentsV1',{kind:'donation',providerView:provider});
 el(target).replaceChildren();for(const r of data.appointments){
   const n=render(target,r.facility+' · '+date(r.startMs)+' · '+r.state+' · Booking '+r.id);
   for(const a of (r.startMs>Date.now()?(provider&&r.state==='requested'?['confirm','decline']:!provider&&['confirmed','requested'].includes(r.state)?['cancel']:[]):[])){
     action(n,a,async()=>{if(!window.confirm(a+' this booking?'))return;await call('updateAppointmentV1',{id:r.id,action:a});await bookings(provider);});
   }
   if(provider&&r.state==='confirmed'&&r.startMs<=Date.now()){
     const select=document.createElement('select');select.setAttribute('aria-label','Blood group verified at facility');
     for(const g of ['','A+','A-','B+','B-','AB+','AB-','O+','O-'])select.add(new Option(g||'Verified blood group',g));n.append(' ',select);
     action(n,'Verify completed donation',async()=>{if(!select.value||!window.confirm('I checked this booking and blood group after the donation took place.'))return;
       await call('verifyCompletedDonationV1',{id:r.id,group:select.value,attest:true});await bookings(true);});
   }
 }if(!data.appointments.length)render(target,'No donation bookings returned.');
}
async function donor(){
 const s=session,uid=auth.currentUser?.uid;if(!uid)return;
 el('donorPanel').hidden=false;el('staffPanel').hidden=true;
 const snap=await getDocsFromServer(collection(db,'users',uid,'donations'));if(session!==s)return;
 const rows=snap.docs.map(d=>d.data()).sort((a,b)=>(b.donationDate?.toMillis?.()||0)-(a.donationDate?.toMillis?.()||0));
 const n=rows.filter(v=>v.source==='hospital-verified').length;
 el('badges').textContent=n+' verified donations · '+n+' Blood Coins (recognition only)';
 el('records').replaceChildren();for(const r of rows)render('records',(r.hospital||'Donation record')+' · '+(r.donationDate?.toDate?.().toLocaleDateString()||'Date unavailable')+' · '+(r.source==='hospital-verified'?'Hospital verified':'Personal record'));
 await bookings(false);
}
async function staff(){
 el('donorPanel').hidden=true;el('staffPanel').hidden=false;el('hospital').replaceChildren();el('staffBookings').replaceChildren();
 // Provider and hospital assignments are independent. Show only the sections authorized by the backend.
 try{const rows=await call('listAssignedHospitalBloodRequestsV1');for(const r of rows.requests)render('hospital',r.bloodGroup+' · '+r.component+' · '+r.confirmedUnits+'/'+r.units+' confirmed · '+r.offerCount+' volunteer offers · '+r.state);
 if(!rows.requests.length)render('hospital','No assigned hospital requests.');}catch{render('hospital','Hospital request list unavailable for this account.');}
 await bookings(true);
}
async function account(u){session++;reset();closeSignup();el('login').hidden=!!u;el('account').hidden=!u;el('donorPanel').hidden=false;el('staffPanel').hidden=true;
 if(!u){status('Sign in to continue.');return;}
 el('identity').textContent=u.email||'Signed in';el('verify').hidden=u.emailVerified;el('verified').hidden=!u.emailVerified;
 if(u.emailVerified){status('Signed in.');try{await donor();}catch{status('Donation activity unavailable. Please refresh.');}}else status('Verify your email, then refresh your account.');
}
async function boot(){
 const response=await fetch('/__/firebase/init.json',{cache:'no-store'});if(!response.ok)throw Error('Missing configuration');
 const config=await response.json();if(config.projectId!=='aihc-81ac1')throw Error('Invalid project');
 const app=initializeApp(config);auth=getAuth(app);db=getFirestore(app);fns=getFunctions(app,'us-central1');await setPersistence(auth,browserSessionPersistence);
 on('emailForm',()=>signInWithEmailAndPassword(auth,el('email').value.trim(),el('password').value),'submit');
 wireSignup();
 on('google',()=>signInWithPopup(auth,new GoogleAuthProvider()));on('logout',()=>signOut(auth));on('verify',()=>sendEmailVerification(auth.currentUser));
 on('reload',async()=>{await auth.currentUser.reload();await auth.currentUser.getIdToken(true);await account(auth.currentUser);});
 on('donor',donor);on('staff',staff);
 on('search',async()=>{const rows=await call('listAppointmentSlotsV1',{city:el('city').value.trim(),kind:'donation'});el('slots').replaceChildren();
 for(const r of rows.slots){const n=render('slots',r.facility+' · '+date(r.startMs));action(n,'Request slot',async()=>{if(!window.confirm('Share this slot choice with the assigned facility?'))return;await call('requestAppointmentV1',{slotId:r.id,consent:true});el('slots').replaceChildren();await bookings(false);});}
 if(!rows.slots.length)render('slots','No available donation slots found.');},'submit');
 onAuthStateChanged(auth,account);
}
boot().catch(()=>status('Portal configuration unavailable. Use the Android app or contact the facility.'));
