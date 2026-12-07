const assert = require('node:assert/strict');
const {readFileSync} = require('node:fs');
const {join} = require('node:path');
const {test} = require('node:test');
const vm = require('node:vm');

const html = readFileSync(join(__dirname, '..', 'blood-portal', 'index.html'), 'utf8');
const source = readFileSync(join(__dirname, '..', 'blood-portal', 'portal.js'), 'utf8')
  .replace(/^import .*;$/gm, '');

async function fixture({verifiedStaff = false, mailFails = false} = {}) {
  const ids = [...html.matchAll(/\bid="([^"]+)"/g)].map(match => match[1]);
  const elements = Object.fromEntries(ids.map(id => [id, {
    value: '', hidden: false, textContent: '', handlers: {},
    addEventListener(event, handler) { this.handlers[event] = handler; },
    replaceChildren() { this.textContent = ''; },
    append(child) { this.textContent += child.textContent; },
    focus() { this.focused = true; },
  }]));
  const events = [];
  let selected;
  elements.signupForm.reset = () => {
    selected = undefined;
    elements.signupEmail.value = elements.signupPassword.value = '';
  };
  elements.signupForm.querySelector = () => selected && {value: selected};
  const auth = {currentUser: null};
  let notify;
  vm.runInNewContext(source, {
    document: {getElementById: id => elements[id], createElement: () => ({textContent: ''})},
    fetch: async () => ({ok: true, json: async () => ({projectId:'aihc-81ac1'})}),
    initializeApp: () => ({}), getAuth: () => auth, getFirestore: () => ({}),
    getFunctions: () => ({}), setPersistence: async () => {},
    browserSessionPersistence: {},
    onAuthStateChanged: (_, fn) => { notify = fn; return fn(null); },
    createUserWithEmailAndPassword: async (...args) => {
      events.push(['create', ...args.slice(1)]);
      auth.currentUser = {uid: 'fixture', email: args[1], emailVerified: false};
      await notify(auth.currentUser);
      return {user: auth.currentUser};
    },
    sendEmailVerification: async () => { events.push(['verify']); if (mailFails) throw Error(); },
    collection: () => ({}), getDocsFromServer: async () => ({docs:[]}),
    httpsCallable: (_, name) => async data => {
      events.push([name, !!data.providerView]);
      if (!verifiedStaff && (data.providerView || name === 'listAssignedHospitalBloodRequestsV1')) {
        throw Error('Assignment required');
      }
      return {data: {requests:[], appointments:[]}};
    },
  });
  await new Promise(resolve => setImmediate(resolve));
  return {elements, events,
    async action(id, type = 'click') {
      await elements[id].handlers[type]({preventDefault() {}});
    },
    select(value) {
      selected = value;
      elements.signupForm.handlers.change({target:{name:'signup-intent', value}});
    },
    async verify() { auth.currentUser.emailVerified = true; await notify(auth.currentUser); },
  };
}

test('Donor signup is a separate keyboard-focusable flow and sends verification only', async () => {
  assert.match(html, /<input type="radio" name="signup-intent" value="donor" required> Donor/);
  assert.match(html, /id="signupTitle" tabindex="-1"/);
  const {elements: e, events, action, select} = await fixture();
  await action('signup');
  assert.equal(e.signupTitle.focused, true);
  assert.equal(e.signupDetails.hidden, true);
  await action('signupForm', 'submit');
  assert.deepEqual(events, []);
  select('donor');
  assert.match(e.signupGuide.textContent, /personal account/);
  e.signupEmail.value = ' fixture@example.test ';
  e.signupPassword.value = 'synthetic-fixture';
  await action('signupForm', 'submit');
  assert.deepEqual(events, [['create','fixture@example.test','synthetic-fixture'], ['verify']]);
  assert.equal(e.signupPanel.hidden, true);
  assert.equal(e.verified.hidden, true);
  assert.equal(e.signupPassword.value, '');
});

test('Blood Bank signup neither provisions access nor sends an assignment request', async () => {
  assert.match(html, /<input type="radio" name="signup-intent" value="blood-bank" required> Blood Bank/);
  const {elements: e, events, action, select, verify} = await fixture({mailFails:true});
  await action('signup');
  select('blood-bank');
  assert.match(e.signupGuide.textContent, /does not send an access request/);
  await action('signupBack');
  assert.equal(e.signupPanel.hidden, true);
  assert.equal(e.signup.focused, true);
  await action('signup');
  assert.equal(e.signupDetails.hidden, true);
  select('blood-bank');
  e.signupEmail.value = 'staff@example.test';
  e.signupPassword.value = 'synthetic-fixture';
  await action('signupForm', 'submit');
  assert.deepEqual(events, [['create','staff@example.test','synthetic-fixture'], ['verify']]);
  assert.match(e.status.textContent, /Account created/);
  await verify();
  await action('staff');
  assert.match(e.hospital.textContent, /unavailable/);
  assert.match(e.status.textContent, /authorization/);
});

test('an existing verified assignment still opens the facility workspace', async () => {
  const {elements: e, events, action, select, verify} = await fixture({verifiedStaff:true});
  await action('signup');
  select('blood-bank');
  await action('signupForm', 'submit');
  await verify();
  await action('staff');
  assert.equal(e.staffPanel.hidden, false);
  assert.match(e.hospital.textContent, /No assigned hospital requests/);
  assert.deepEqual(events.slice(-2), [
    ['listAssignedHospitalBloodRequestsV1',false],['listAppointmentsV1',true],
  ]);
});
