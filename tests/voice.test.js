// Tests for web/voice.js with stand-ins for the browser and for LiveKit. Run: node --test tests/voice.test.js
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const vm = require('node:vm');

const source = fs.readFileSync(path.join(__dirname, '../web/voice.js'), 'utf8');
const settle = () => new Promise((resolve) => setImmediate(resolve));
const pass = '{"t":"voicePass","url":"wss://voice","token":"secret"}';
const hearing = (...people) => JSON.stringify({ t: 'hearing', people });

function openPage() {
	const page = { rooms: [], reports: [], microphone: async () => {}, connect: async () => {} };

	class Room {
		constructor() {
			this.handlers = {};
			this.log = [];
			this.activeSpeakers = [];
			this.remoteParticipants = new Map();
			this.canPlaybackAudio = true;
			const room = this;
			this.localParticipant = {
				identity: '1',
				isMicrophoneEnabled: false,
				setTrackSubscriptionPermissions(everyone, list) {
					room.log.push(['allow', everyone, ...list.map((entry) => entry.participantIdentity)]);
				},
				async setMicrophoneEnabled(on) {
					await page.microphone(on);
					this.isMicrophoneEnabled = on;
				},
			};
			page.rooms.push(this);
		}
		on(event, handler) {
			this.handlers[event] = handler;
			return this;
		}
		async connect(url, token) {
			this.log.push(['connect', url, token]);
			await page.connect();
		}
		disconnect() {
			this.log.push(['disconnect']);
		}
		meet(identity) {
			const person = { identity, trackPublications: new Map(), setVolume(volume) { this.volume = volume; } };
			this.remoteParticipants.set(identity, person);
			this.handlers.ParticipantConnected(person);
			return person;
		}
	}

	class FakeWebSocket extends EventTarget {
		constructor(url) {
			super();
			this.url = url;
		}
		say(data) {
			this.dispatchEvent(Object.assign(new Event('message'), { data }));
		}
	}

	const window = {
		WebSocket: FakeWebSocket,
		location: { host: 'office.example' },
		addEventListener() {},
		LivekitClient: {
			Room,
			RoomEvent: new Proxy({}, { get: (_, name) => name }),
			AudioPresets: {},
		},
	};
	vm.runInNewContext(source, {
		window,
		URL,
		document: {
			createElement: () => ({ remove() {} }),
			head: { append: (script) => setImmediate(script.onload) },
			body: { append() {} },
		},
		navigator: {},
		localStorage: { getItem: () => null, setItem() {} },
		console: { error() {}, warn() {} },
	});
	page.voice = window.offichatVoice;
	page.voice.listen((json) => page.reports.push(JSON.parse(json)));
	page.open = (url = 'wss://office.example/ws') => new window.WebSocket(url);
	page.enter = async () => {
		const socket = page.open();
		socket.say(pass);
		await settle();
		await settle();
		return socket;
	};
	return page;
}

test('nobody may hear us before the server says who', async () => {
	const page = openPage();
	await page.enter();
	assert.deepEqual(page.rooms[0].log, [['allow', false], ['connect', 'wss://voice', 'secret']]);
	assert.deepEqual(page.reports.at(-1), { connected: true });
});

test('the people around us get our sound, and we get theirs at the given volume', async () => {
	const page = openPage();
	const socket = await page.enter();
	const [room] = page.rooms;
	const near = room.meet('2');
	const far = room.meet('3');
	socket.say(hearing({ id: 2, volume: 0.4 }));
	assert.deepEqual(room.log.at(-1), ['allow', false, '2']);
	assert.equal(near.volume, 0.4);
	assert.equal(far.volume, 0);
	page.voice.setDeafened(true);
	assert.equal(near.volume, 0);
	socket.say(hearing());
	assert.deepEqual(room.log.at(-1), ['allow', false]);
});

test('another WebSocket is not listened to', async () => {
	const page = openPage();
	page.open('wss://elsewhere.example/ws').say(pass);
	page.open('wss://office.example/other').say(pass);
	await settle();
	assert.equal(page.rooms.length, 0);
});

test('losing the server ends voice, and the microphone comes back with it', async () => {
	const page = openPage();
	const socket = await page.enter();
	page.voice.setMicrophone(true);
	await settle();
	assert.deepEqual(page.reports.at(-1), { microphone: true });
	socket.dispatchEvent(new Event('close'));
	assert.deepEqual(page.rooms[0].log.at(-1), ['disconnect']);
	assert.deepEqual(page.reports.at(-1), { connected: false, microphone: false, speaking: [] });
	await page.enter();
	await settle();
	assert.equal(page.rooms[1].localParticipant.isMicrophoneEnabled, true);
});

test('a refused microphone is reported and voice goes on', async () => {
	const page = openPage();
	await page.enter();
	page.microphone = async () => {
		throw Object.assign(new Error(), { name: 'NotAllowedError' });
	};
	page.voice.setMicrophone(true);
	await settle();
	assert.deepEqual(page.reports.at(-1), { microphone: false, error: 'microphone_blocked' });
	assert.ok(!page.rooms[0].log.some(([what]) => what === 'disconnect'));
});

test('leaving while still connecting leaves nothing open', async () => {
	const page = openPage();
	let connected;
	page.connect = () => new Promise((resolve) => { connected = resolve; });
	await page.enter();
	page.voice.leave();
	connected();
	await settle();
	assert.deepEqual(page.rooms[0].log.at(-1), ['disconnect']);
	assert.ok(!page.reports.some((report) => report.connected));
});

test('a media server that cannot be reached is a failed join', async () => {
	const page = openPage();
	page.connect = async () => {
		throw new Error('unreachable');
	};
	await page.enter();
	assert.deepEqual(page.reports.at(-1), { connected: false, error: 'voice_failed' });
});
