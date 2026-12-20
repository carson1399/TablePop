const assert = require('node:assert/strict');
const fs = require('node:fs');
const night = process.argv[2] === 'night';
const get = file => JSON.parse(fs.readFileSync('states/' + file));
const localStorage = {
  getItem: key => localStorage[key] || null,
  setItem: (key, value) => localStorage[key] = value,
  removeItem: key => delete localStorage[key]
};
const sessionStorage = localStorage;
const ctx = { clearRect() {}, fillText() {}, beginPath() {}, moveTo() {}, lineTo() {}, stroke() {} };
const canvas = {
  width: 600, height: 420, getContext: () => ctx, setPointerCapture() {},
  getBoundingClientRect: () => ({ left: 0, top: 0, width: 300, height: 210 })
};
const root = {};
const els = {
  app: root, lastGuess:{}, giveUp:{}, lastWord:{value:"Word"}, subtitle: {}, guessForm: {}, drawGuess: { value: 'Cat' },
  lanCanvas: canvas, firstRelay: canvas, lastRelay: canvas, relayBoard: canvas,
  relayGuessImage: canvas, connectionNotice: { hidden: true }
};
let hide;
const document = {
  addEventListener: (event, handler) => { if (event === 'visibilitychange') hide = handler; },
  getElementById: id => (id && id.startsWith('relayStep_') ? canvas : els[id])
};

// ROOM_SCRIPT

state = { lang: 'zh-Hant' };
assert.strictEqual(t('English', '中文'), '中文');
state = null;

function checkScreen() {
  root.innerHTML = '';
  document.hidden = false;
  if (night) {
    hideNightSecret = true;
    hideDaySecret = true;
    render(true);
    if (state.phase === 'night' || state.phase === 'discuss') {
      const card = state.phase === 'night' ? 'private-night' : 'private-day';
      assert.ok(root.innerHTML.includes(card + ' card-back'));
      assert.ok(!root.innerHTML.includes('role-badge role-img') && !root.innerHTML.includes('submitNight('));
      hideNightSecret = hideDaySecret = false;
      render(true);
      assert.ok(root.innerHTML.includes(card) && !root.innerHTML.includes('card-back'));
    }
  }
  else { hideSecret = false; pickingVote = false; draftVote = ""; }
  render(true);
  assert.ok(root.innerHTML.replace(/<[^>]*>/g, '').trim().length > 0);
  if (state.phase === 'night') {
    assert.ok(root.innerHTML.includes(state.myInitialRole.title));
    assert.ok(root.innerHTML.includes('role-badge role-img') && !root.innerHTML.includes('/role-art/'));
    const before = state;
    state = {...state, nightSubmitted:true, myInitialRole:{...state.myInitialRole,id:'detective',title:'old-role',ability:'old-action'},
             myFinalRoleIfKnown:{...state.myInitialRole,id:'demon',title:'new-role'},nightNote:'private-clue'};
    render(true);
    assert.ok(root.innerHTML.includes('new-role') && !root.innerHTML.includes('old-action'));
    document.hidden = true;
    hide();
    assert.ok(!root.innerHTML.includes('private-clue') && !root.innerHTML.includes('new-role'));
    state = before;
    assert.ok(root.innerHTML.includes('private-night card-back') && !root.innerHTML.includes('role-badge role-img'));
  }
  if (state.phase === 'study') {
    for (const item of state.studyItems) assert.ok(root.innerHTML.includes(esc(item)));
  }
  if (!night && state.phase === 'reveal' && state.gameId === 'imposter') {
    assert.ok(root.innerHTML.includes(esc(state.secretWord)) && root.innerHTML.includes('<details>'));
    assert.ok(root.innerHTML.includes(state.revealPositive ? 'class="trophy"' : '/detective.png'));
    for (const p of state.players) assert.ok(root.innerHTML.includes(portrait(p.avatar, 36)));
    if (state.mySubmitted) {
      assert.ok(root.innerHTML.includes('id="reviewVote"'));
      reviewVote();
      assert.ok(root.innerHTML.includes(esc(state.mySelectionText) + ' · '));
      reviewVote();
      assert.ok(!root.innerHTML.includes('id="confirmVote"'));
    }
  }
  if (state.phase === 'summary' && state.isDrawingGame && state.players.length === 2)
    assert.ok(root.innerHTML.includes('id="duoTotal"') && root.innerHTML.includes('<h1>4</h1>'));
  if (state.phase !== 'active') return;
  if (state.interactionMode === 'ab_choice' && !state.mySubmitted) {
    assert.strictEqual((root.innerHTML.match(/aria-pressed="false"/g) || []).length, 2);
    assert.ok(!root.innerHTML.includes('side dimmed'));
    draftChoice = state.choices[0].id;
    render(true);
    assert.strictEqual((root.innerHTML.match(/aria-pressed="true"/g) || []).length, 1);
    assert.ok(root.innerHTML.includes('side dimmed'));
    draftChoice = null;
    render(true);
  }
  if (state.isDrawingGame) assert.strictEqual(root.innerHTML.includes('id="guessForm"'), state.playerId === state.guesserID);
  if (state.interactionMode === 'final_guess') {
    assert.strictEqual(root.innerHTML.includes('id="lastGuess"'), state.spotlightPlayerId === state.playerId);
    assert.ok(!root.innerHTML.includes('openVote') && !state.secretWord && !state.privateTitle);
  }
  if (isBallot(state)) {
    const me = state.players.find(p => p.id === state.playerId);
    const isOut = state.caughtImposterID === me.id;
    const word = esc(state.privateTitle || state.publicPrompt);
    const hand = () => root.innerHTML.split('</section>')[0];
    assert.ok(root.innerHTML.includes(portrait(me.avatar, 34)));
    assert.ok(root.innerHTML.includes(esc(me.name)));
    assert.ok(root.innerHTML.includes('vote-round'));
    assert.ok(!root.innerHTML.includes('vote-option'));
    assert.ok(root.innerHTML.includes('vote-card vote-hand'));
    if (state.mySubmitted || isOut) {
      assert.ok(root.innerHTML.includes('role="status"'));
      assert.ok(!root.innerHTML.includes('openVote') && !hand().includes(word));
      if (isOut) assert.ok(!hand().includes('reviewVote'));
      else {
        assert.ok(hand().includes('reviewVote') && state.mySelectionText);
        assert.ok(!hand().includes(esc(state.mySelectionText)));
        reviewVote();
        assert.ok(hand().includes(esc(state.mySelectionText)) && !hand().includes('confirmVote'));
        reviewVote();
        assert.ok(!hand().includes(esc(state.mySelectionText)));
        reviewVote();
        document.hidden = true;
        hide();
        assert.ok(!hand().includes(esc(state.mySelectionText)) && reviewTimer === null);
        document.hidden = false;
      }
      return;
    }
    assert.ok(root.innerHTML.includes('openVote') && hand().includes(word));
    document.hidden = true;
    hide();
    assert.ok(root.innerHTML.includes('vote-card vote-hand') && !hand().includes(word));
    document.hidden = false;
    hideSecret = false;
    render(true);
    assert.ok(hand().includes(word));
    changeVotePage(true);
    assert.ok(!root.innerHTML.includes('vote-hand') && root.innerHTML.includes('confirmVote" disabled'));
    const candidates = state.players.filter(p => p.id !== state.caughtImposterID &&
      (state.interactionMode !== 'imposter_vote' || p.id !== me.id));
    assert.equal((root.innerHTML.match(/class="vote-option"/g) || []).length, candidates.length);
    for (const p of candidates) {
      assert.ok(root.innerHTML.includes(portrait(p.avatar, 50)));
      assert.ok(root.innerHTML.includes('data-player="' + p.id + '"'));
    }
    draftVote = candidates[0].id;
    render(true);
    assert.ok(root.innerHTML.includes('aria-pressed="true"') && !root.innerHTML.includes('confirmVote" disabled'));
    changeVotePage(false);
    assert.ok(root.innerHTML.includes('vote-hand') && !hand().includes(word));
  }
  for (const ch of state.choices) assert.ok(root.innerHTML.includes(esc(ch.label)));
  if (state.canDraw) assert.ok(root.innerHTML.includes(esc(state.privateTitle)));
  if (state.partyRound?.prompt) assert.ok(root.innerHTML.includes(esc(state.partyRound.prompt)));
}

const files = fs.readdirSync('states').filter(file => night === /^(night|day|result)_/.test(file));
assert.ok(files.length > 0);
for (const file of files) {
  state = get(file);
  try { checkScreen(); }
  catch (error) { console.error(file); throw error; }
}
console.log('PASS', files.length, 'web states');

async function checkRecovery() {
  state = get(night ? 'night_chinese.json' : 'imposter_chinese_start_0.json');
  const connected = state;
  token = 'valid';
  fetchRoomState = async () => null;
  await poll();
  await poll();
  assert.ok(root.inert && !els.connectionNotice.hidden);
  fetchRoomState = async () => ({ ...connected });
  await poll();
  assert.ok(!root.inert && els.connectionNotice.hidden && token === 'valid');
  if (night) assert.ok(hideNightSecret && root.innerHTML.includes('private-night card-back'));
  if (!night) {
    draftVote = 'old';
    api = async () => get('imposter_chinese_tie_0.json');
    await submitPayload({ action: 'vote', targetId: 'old' });
    assert.equal(draftVote, '');
    assert.ok(hideSecret && !pickingVote && !root.innerHTML.split('</section>')[0].includes(esc(state.privateTitle)));
    state.secondsLeft = 16;
    assert.equal(clockColor(), 'white');
    state.secondsLeft = 15;
    assert.equal(clockColor(), 'var(--gold1)');
    state.secondsLeft = 5;
    assert.equal(clockColor(), 'var(--danger)');
    let sent = null;
    submitPayload = payload => { sent = payload; };
    els.estimateInput = { setCustomValidity() {}, reportValidity() {} };
    for (const value of ['', '12.5', '1e3', '12345678901234567890']) {
      els.estimateInput.value = value;
      submitEstimate();
      assert.equal(sent, null);
    }
    els.estimateInput.value = '42';
    submitEstimate();
    assert.equal(sent.numberValue, 42);
  }
  console.log('PASS web reconnect', night ? 'One Night' : 'universal');
}
checkRecovery().catch(error => { console.error(error); process.exitCode = 1; });
