const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const {createRequire} = require('node:module');
const vm = require('node:vm');

// Execute the actual callable handlers with the real access policy and an isolated
// Firestore double. No Firebase project, credentials, or patient records are used.
class HttpsError extends Error {
  constructor(code, message) { super(message); this.code = code; }
}
const source = require.resolve('./plus_doctor_registration');
const moduleDouble = {exports:{}};
const localRequire = createRequire(source);
vm.runInThisContext('(function(require,module){\n' + fs.readFileSync(source,'utf8') + '\n})', {filename:source})(name => {
  if (name === 'firebase-functions/v2/https') return {onCall:(_options,handler)=>handler,HttpsError};
  if (name === 'firebase-admin/firestore') return {FieldValue:{serverTimestamp:()=>0}};
  return localRequire(name);
}, moduleDouble);

function fixture(patch={}, role='platformCredentialReviewer') {
  const now=Date.now(), subject='doctor', actor='reviewer';
  const record={organizationId:'hospital',status:'pendingPlatformReview',hospitalReviewer:'first',hospitalEvidenceRef:'evidence',council:'TEST',registrationNumber:'123',...patch};
  const rows={plusDoctorCredentialsV1:{[subject]:record},plusCredentialReviewersV1:{[actor]:{active:true,role,organizationId:'hospital',accessUntilMs:now+60000}},verifiedHospitalsV1:{hospital:{active:true,verified:true}}};
  const writes=[];
  function collection(name, filters=[]) {
    const docs=rows[name]??{};
    return {
      doc(id='generated') {
        if(typeof id!=='string'||!id||id.includes('/')) throw new TypeError('invalid document path');
        return {get:async()=>({data:()=>docs[id]})};
      },
      where(key,op,value) {assert.equal(op,'==');return collection(name,[...filters,[key,value]]);},
      limit() {return this;},
      async get() {return {docs:Object.entries(docs).filter(([,row])=>filters.every(([k,v])=>row[k]===v)).map(([id,row])=>({id,data:()=>row}))};},
    };
  }
  const db={collection,runTransaction:fn=>fn({get:ref=>ref.get(),update:(_ref,data)=>writes.push(data),create:(_ref,data)=>writes.push(data)})};
  const req={auth:{uid:actor,token:{email_verified:true,firebase:{sign_in_second_factor:'totp'},auth_time:Math.floor(now/1000)}},data:{subjectUid:subject,decision:'approve',evidenceRef:'platformEvidence',validUntilMs:now+86400000}};
  return {api:moduleDouble.exports(db),req,writes};
}

test('platform review rejects missing, malformed, same or self hospital reviewer and missing evidence', async()=>{
  for(const patch of [{hospitalReviewer:undefined},{hospitalReviewer:''},{hospitalReviewer:'a/b'},{hospitalReviewer:'reviewer'},{hospitalReviewer:'doctor'},{hospitalEvidenceRef:undefined},{hospitalEvidenceRef:'a/b'}]) {
    const {api,req,writes}=fixture(patch);
    await assert.rejects(api.reviewPlusDoctorRegistrationV1(req),{code:'permission-denied'},JSON.stringify(patch));
    assert.equal(writes.length,0);
    assert.deepEqual((await api.listPlusCredentialReviewQueueV1(req)).requests,[]);
  }
});
test('malformed stored hospital identifier is denied before a document lookup', async()=>{
  const {api,req,writes}=fixture({organizationId:'bad/path'});
  await assert.rejects(api.reviewPlusDoctorRegistrationV1(req),{code:'permission-denied'});
  assert.equal(writes.length,0);
});
test('valid independent platform review remains available and approves with audit', async()=>{
  const {api,req,writes}=fixture();
  assert.equal((await api.listPlusCredentialReviewQueueV1(req)).requests.length,1);
  assert.equal((await api.reviewPlusDoctorRegistrationV1(req)).status,'approved');
  assert.equal(writes.length,2);
  assert.equal(writes[0].platformReviewer,'reviewer');
});
test('valid hospital reviewer can advance a first-stage registration', async()=>{
  const {api,req,writes}=fixture({status:'pendingHospitalReview',hospitalReviewer:undefined,hospitalEvidenceRef:undefined},'hospitalCredentialReviewer');
  assert.equal((await api.listPlusCredentialReviewQueueV1(req)).requests.length,1);
  assert.equal((await api.reviewPlusDoctorRegistrationV1(req)).status,'pendingPlatformReview');
  assert.equal(writes[0].hospitalReviewer,'reviewer');
  assert.equal(writes.length,2);
});
