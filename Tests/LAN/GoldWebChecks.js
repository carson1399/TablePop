// Exercise the bundled canvas script with snapshots produced by GoldChecks.swift.
const fs = require('node:fs');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const script = fs.readFileSync('GoldMinerClassic.html','utf8').split('<script>')[1].split('</script>')[0];
const state = name => JSON.parse(fs.readFileSync('gold-' + name + '.json','utf8'));
const board = state('play');
const noop = () => {};
const context = new Proxy({ measureText: () => ({width:75}) }, {
  get(obj,key) { return obj[key] || (() => context); }
});

function client(web = false) {
  const nodes = new Map(), messages = [], timers = new Map(), storage = new Map();
  const musicStarts = [];
  const audioParam = () => ({setValueAtTime:noop,exponentialRampToValueAtTime:noop});
  class AudioContext {
    constructor() {
      this.sampleRate = 22050;
      this.currentTime = 0;
      this.state = 'running';
      this.destination = {};
    }
    createBuffer(channels, length) {
      const data = new Float32Array(length);
      return {getChannelData: () => data};
    }
    createBufferSource() {
      return { connect:noop, disconnect:noop, stop(){this.stopped=true;},
        start(){if (this.loop) musicStarts.push(this);} };
    }
    createGain(){return {gain:audioParam(),connect:noop};}
    createOscillator(){return {frequency:audioParam(),connect:noop,start:noop,stop:noop};}
    createBiquadFilter(){return {frequency:audioParam(),connect:noop};}
  }
  function element() {
    return { classList:{add:noop,remove:noop,toggle:noop}, style:{}, value:'', children:[],
      attributes:{}, setAttribute(key, value){this.attributes[key]=value;}, focus:noop,
      getContext:()=>context, addEventListener(type,fn){ this[type]=fn; },
      get innerHTML(){return this.html || '';},
      set innerHTML(html){
        this.html=html;
        for (const c of this.children) if (c.id) nodes.delete(c.id);
        this.children=[];
      },
      appendChild(c){this.children.push(c); if (c.id) nodes.set(c.id,c);} };
  }
  const node = id => {
    if (!nodes.has(id)) nodes.set(id,element());
    return nodes.get(id);
  };
  let next = 1, response = {...state('lobby'), playerId:null};
  const env = {
    console:{error:(msg,e)=>{throw e;}}, performance:{now:()=>1000},
    document:{ addEventListener:noop, documentElement:{style:{setProperty:noop}}, getElementById:node, createElement:element }, innerWidth:390, innerHeight:844,
    requestAnimationFrame:noop, Image:class {}, AbortController, AudioContext, addEventListener:noop,
    localStorage:{ getItem:key=>storage.get(key), setItem:(key,value)=>storage.set(key,value) },
    setTimeout:fn=>{timers.set(++next,fn);return next;},clearTimeout:id=>timers.delete(id),
    webkit:{messageHandlers:{goldMiner:{postMessage:msg=>messages.push(msg)}}},
    async fetch(path,options) {
      if (path === '/api/action') messages.push(JSON.parse(options.body));
      const data = path === '/api/join' ? {token:'test'} : response;
      return {ok:true,json:async()=>data};
    }
  };
  env.window = env;
  if (web) env.__LAN_ROOM_CODE__ = board.roomCode;
  vm.createContext(env);
  const run = js=>vm.runInContext(js, env);
  run(script);
  async function poll(snapshot) {
    response = snapshot;
    const calls = [...timers].filter(([id,fn])=>fn.name==='pollLANWeb');
    assert.equal(calls.length,1);
    timers.delete(calls[0][0]);
    await calls[0][1]();
  }
  return {env,node,messages,run,poll,musicStarts,storage};
}

async function check() {
  const local = client();
  const {run,env} = local;
  env.initGoldMiner({lang:'zh'});
  const tap = x => local.node('gameCanvas').pointerdown({preventDefault:noop, clientX:x});
  env.updateLANState(state('solo'));
  run('mainLoop(1020)');
  run('mainLoop(1050)');
  const aim = run('visibleCasts[0].angle');
  const claw = run('clawAngles.get(lanState.playerId)');
  assert(Math.abs(claw - aim) > 0 && Math.abs(claw - aim) <= 0.18);
  tap(300);
  assert.equal(local.messages.at(-1).seat,0);
  assert.equal(local.messages.at(-1).angle,aim);
  local.node('settingsBtn').onclick();
  assert.equal(local.node('musicSwitch').attributes['aria-pressed'],'true');
  const music = local.musicStarts.at(-1);
  assert(music && music.buffer.getChannelData(0).some(x => x !== 0));
  local.node('effectsSwitch').onclick();
  assert.deepEqual(JSON.parse(JSON.stringify(local.messages.at(-1))),
    {type:'audioPreferences',effects:false,music:true});
  assert(!music.stopped);
  local.node('musicSwitch').onclick();
  assert(music.stopped);
  local.node('musicSwitch').onclick();
  assert.equal(local.musicStarts.length,2);
  local.node('audioDone').onclick();
  env.updateLANState(state('shared'));
  run('mainLoop(1020)');
  tap(10);
  tap(330);
  assert.equal(local.messages.at(-2).seat,0);
  assert.equal(local.messages.at(-1).seat,1);
  assert.equal(local.node('bottomControls').children.length,2);
  const hauling = state('shared');
  hauling.miners[1].hookState = 'retracting';
  hauling.miners[1].dynamite = 1;
  hauling.miners[1].caughtItemID = hauling.items[0].id;
  hauling.miners[1].hookLength = 400;
  hauling.miners[1].boostLeft = 5;
  hauling.miners[1].retractSpeed = 535;
  hauling.perks = ['strength'];
  env.updateLANState(hauling);
  const frameLength = run(`
    let observedLength;
    const drawMiner = drawMinerAndHook;
    drawMinerAndHook = m => {
      if (m.caughtItemID) observedLength = m.hookLength;
    };
    mainLoop(1030);
    drawMinerAndHook = drawMiner;
    observedLength
  `);
  assert(Math.abs(frameLength - (400 - 535 * 0.03)) < 1e-6);
  assert.equal(local.node('gear0').disabled,true);
  assert.equal(local.node('gear1').disabled,false);
  local.node('gear1').pointerdown({preventDefault:noop,stopPropagation:noop});
  assert.equal(local.messages.at(-1).seat,1);
  assert.equal(local.messages.at(-1).action,'dynamite');

  const offlineAudio = client();
  offlineAudio.env.initGoldMiner({lang:'zh',usesNativeAudio:true});
  offlineAudio.env.updateLANState(hauling);
  offlineAudio.run('mainLoop(1020); soundSystem.playSound = () => { throw Error("Duplicate blast"); }');
  offlineAudio.node('gear1').pointerdown({preventDefault:noop,stopPropagation:noop});
  assert.equal(offlineAudio.messages.at(-1).action,'dynamite');
  assert.equal(offlineAudio.musicStarts.length,0);

  env.updateLANState(state('store'));
  const item = state('store').shop.offers[0];
  local.node('shopGrid').children[0].onclick();
  assert.equal(local.messages.at(-1).action,'buy:'+item.id);
  local.node('nextLevelBtn').onclick();
  assert.equal(local.messages.at(-1).action,'advance');
  local.messages.length = 0;
  env.updateLANState(state('ready'));
  run('mainLoop(1020)');
  tap(10);
  assert(!local.messages.some(m=>m.action));
  env.updateLANState(board);
  run('mainLoop(1030)');
  tap(10);
  const packet = local.messages.at(-1);
  assert.equal(packet.attempt, board.attempt);
  const me = board.miners.find(m=>m.id===board.playerId);
  assert.equal(packet.cast,me.cast);
  assert(Math.abs(packet.angle-me.angle-me.swingDir*board.swingSpeed*0.03)<1e-6);
  assert.equal(run('RAIL_Y'),278);
  assert.equal(run('WORLD_H'),1380);
  const web = client(true);
  await new Promise(resolve=>setImmediate(resolve));
  await web.node('lanJoinBtn').onclick();
  await web.poll(state('lobby'));
  assert(web.node('lanLobbyList').innerHTML.includes('lawyer.png'));
  await web.poll(board);
  web.run('mainLoop(1040);fireAction("drop",1)');
  assert.equal(web.messages.at(-1).token,'test');
  web.node('settingsBtn').onclick();
  web.node('musicSwitch').onclick();
  assert.equal(web.storage.get('gr_music'),'false');
  await web.poll(state('pass'));
  assert(web.node('nextLevelBtn').disabled);
  web.node('shopGrid').children[0].onclick();
  assert(web.messages.at(-1).action.startsWith('buy:'));
  await web.poll(state('bought'));
  assert(web.node('shopBalance').textContent.includes(state('bought').shop.balance));
  await web.poll(state('fail'));
  assert(web.node('resTitle').textContent.includes('未达标'));
  assert(web.node('resSub').textContent.includes('全队剩余 2 条命'));
  await web.poll(state('game-over'));
  assert.equal(web.node('resTitle').textContent,'淘金结束');
  assert(web.node('retryBtn').disabled);
  env.updateLANState({...state('game-over'),playerId:board.miners.find(m => m.isHost).id});
  assert.equal(local.node('retryBtn').textContent,'再来一局');
  local.node('retryBtn').onclick();
  assert.equal(local.messages.at(-1).action,'advance');
  await web.poll(state('three'));
  web.run('mainLoop(1030)');
  await web.poll({...state('three'),phase:'result'});
  assert(!web.node('resBody').innerHTML.includes('<b>Guest'));
  console.log('PASS Gold Rush canvas · claw motion, independent audio settings, shared controls, shopping, host & QR play');
}
check().catch(err=>{console.error(err);process.exitCode=1;});
