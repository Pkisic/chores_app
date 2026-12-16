import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { readFileSync } from 'fs';
import { doc, getDoc, setDoc, updateDoc, deleteDoc, collection, getDocs, writeBatch, Timestamp, query, where, limit } from 'firebase/firestore';
const env = await initializeTestEnvironment({ projectId: 'demo-chores', firestore: { rules: readFileSync('../firestore.rules','utf8') } });
const A = env.authenticatedContext('alice').firestore();
const B = env.authenticatedContext('bob').firestore();
const E = env.authenticatedContext('eve').firestore();
const U = env.unauthenticatedContext().firestore();
const now = Timestamp.now();
let n=0, bad=0;
async function t(name, p){ n++; try{ await p; console.log('ok  ', name);}catch(e){bad++; console.log('FAIL', name, e.message.split('\n')[0]);} }
// create (batch)
const create = (db, hid, code, uid) => { const b = writeBatch(db);
  b.set(doc(db,'households',hid), {invite_code: code, created_at: now, created_by: uid});
  b.set(doc(db,'invites',code), {household_id: hid});
  b.set(doc(db,'households',hid,'members',uid), {display_name:'A', joined_at: now});
  return b.commit(); };
await t('alice creates household', assertSucceeds(create(A,'h1','ABCDEF','alice')));
await t('eve cannot reuse code (collision)', assertFails(create(E,'h2','ABCDEF','eve')));
await t('eve create with bad code fails', assertFails(create(E,'h3','abc','eve')));
await t('eve cannot spoof created_by', assertFails(create(E,'h4','ZZZZZZ','alice')));
await t('household without invite fails', assertFails(setDoc(doc(E,'households','h5'),{invite_code:'YYYYYY',created_at:now,created_by:'eve'})));
await t('eve cannot list households', assertFails(getDocs(collection(E,'households'))));
await t('eve cannot query by invite_code', assertFails(getDocs(query(collection(E,'households'), where('invite_code','==','ABCDEF'), limit(1)))));
await t('eve cannot list invites', assertFails(getDocs(collection(E,'invites'))));
await t('eve cannot get h1', assertFails(getDoc(doc(E,'households','h1'))));
await t('eve cannot read chores', assertFails(getDocs(collection(E,'households','h1','chores'))));
await t('eve cannot join without code', assertFails(setDoc(doc(E,'households','h1','members','eve'),{display_name:'E',joined_at:now})));
await t('eve cannot join with wrong code', assertFails(setDoc(doc(E,'households','h1','members','eve'),{display_name:'E',joined_at:now,invite_code:'QQQQQQ'})));
await t('eve cannot add bob as member', assertFails(setDoc(doc(E,'households','h1','members','bob'),{display_name:'B',joined_at:now,invite_code:'ABCDEF'})));
await t('unauth cannot get invite', assertFails(getDoc(doc(U,'invites','ABCDEF'))));
await t('bob gets invite', assertSucceeds(getDoc(doc(B,'invites','ABCDEF'))));
await t('bob joins with code', assertSucceeds(setDoc(doc(B,'households','h1','members','bob'),{display_name:'B',joined_at:now,invite_code:'ABCDEF'})));
await t('bob reads household', assertSucceeds(getDoc(doc(B,'households','h1'))));
await t('bob lists members', assertSucceeds(getDocs(collection(B,'households','h1','members'))));
await t('bob writes chore', assertSucceeds(setDoc(doc(B,'households','h1','chores','c1'),{name:'x'})));
await t('bob queries time_logs', assertSucceeds(getDocs(query(collection(B,'households','h1','time_logs'), where('person_id','==','bob'), where('ended_at','==',null)))));
await t('bob cannot change invite_code', assertFails(updateDoc(doc(B,'households','h1'),{invite_code:'BBBBBB'})));
await t('bob cannot delete household', assertFails(deleteDoc(doc(B,'households','h1'))));
await t('bob cannot rename alice', assertFails(updateDoc(doc(B,'households','h1','members','alice'),{display_name:'z'})));
await t('unknown subcollection denied', assertFails(setDoc(doc(B,'households','h1','junk','x'),{a:1})));
await t('existing member can rejoin with the code', assertSucceeds(setDoc(doc(B,'households','h1','members','bob'),{display_name:'B2',joined_at:Timestamp.now(),invite_code:'ABCDEF'})));
await t('existing member with a wrong code cannot rewrite joined_at', assertFails(setDoc(doc(B,'households','h1','members','bob'),{display_name:'B',joined_at:Timestamp.now(),invite_code:'QQQQQQ'})));
// legacy household (no created_by), member added by hand
await env.withSecurityRulesDisabled(async (c) => {
  const d = c.firestore();
  await setDoc(doc(d,'households','legacy'),{invite_code:'LEGACY',created_at:now});
  await setDoc(doc(d,'households','legacy','members','bob'),{display_name:'B',joined_at:now});
});
await t('member of a household without created_by can read and write chores', assertSucceeds((async()=>{
  await setDoc(doc(B,'households','legacy','chores','c1'),{name:'x'});
  await getDocs(collection(B,'households','legacy','chores'));
})()));
await t('alice revokes invite', assertSucceeds(deleteDoc(doc(A,'invites','ABCDEF'))));
await t('eve cannot delete invites', assertFails(deleteDoc(doc(E,'invites','ZZZZZZ'))));
await env.cleanup(); console.log(`${n-bad}/${n} passed`); process.exit(bad?1:0);
