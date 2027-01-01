// Tests for web/voice.js with stand-ins for the browser and for LiveKit. Run: node --test tests/voice.test.js
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const vm = require('node:vm');

const source = fs.readFileSync(path.join(__dirname, '../web/voice.js'), 'utf8');
const settle = () => new Promise((resolve) => setImmediate(resolve));
const pass = '{"t":"voicePass","url":"wss://voice","token":"secret","key":"for us only"}';
const hearing = (...people) => JSON.stringify({ t: 'hearing', people, heardBy: people.map(({ id }) => id) });

function openPage(stored = {}) {
	const page = { canEncrypt: true, stored, rooms: [], reports: [], microphone: async () => {}, screen: async () => {}, shown: null, cameras: [], connect: async () => {} };

	class Room {
		constructor(options) {
			this.options = options;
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
				isCameraEnabled: false,
				async setCameraEnabled(on, options) {
					page.cameraOptions = options;
					this.isCameraEnabled = on;
				},
				async unpublishTrack() {
					this.isCameraEnabled = false;
				},
				getTrackPublication(source) {
					if (source === 'microphone') {
						return { track: { mediaStreamTrack: 'mine' } };
					}
					return source === 'camera' && this.isCameraEnabled ? { track: 'own', isMuted: false } : undefined;
				},
				isScreenShareEnabled: false,
				async setScreenShareEnabled(on) {
					await page.screen(on);
					this.isScreenShareEnabled = on;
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
		async connect(url, token, options) {
			this.log.push(['connect', url, token]);
			assert.equal(options.autoSubscribe, false);
			assert.ok(this.isEncrypted, 'encrypted before connecting');
			await page.connect();
		}
		async setE2EEEnabled(on) {
			this.isEncrypted = on;
		}
		disconnect() {
			this.log.push(['disconnect']);
		}
		meet(identity) {
			const person = {
				identity,
				trackPublications: new Map(),
				setVolume(volume, source = 'microphone') { this[source === 'microphone' ? 'volume' : 'screenVolume'] = volume; },
				getTrackPublication(source) { return this.trackPublications.get(source); },
			};
			this.remoteParticipants.set(identity, person);
			this.handlers.ParticipantConnected(person);
			return person;
		}
		publish(person, source) {
			const publication = {
				kind: source === 'microphone' ? 'audio' : 'video',
				source,
				subscribed: false,
				setSubscribed(on) { this.subscribed = on; },
			};
			person.trackPublications.set(source, publication);
			this.handlers.TrackPublished(publication, person);
			return publication;
		}
	}

	class FakeWebSocket extends EventTarget {
		constructor(url) {
			super();
			this.url = url;
		}
		static OPEN = 1;
		readyState = 1;
		sent = [];
		send(text) { this.sent.push(JSON.parse(text)); }
		say(data) {
			this.dispatchEvent(Object.assign(new Event('message'), { data }));
		}
	}

	const window = {
		WebSocket: FakeWebSocket,
		location: { host: 'office.example' },
		addEventListener() {},
		offichatScreenView: {
			setOwn(video) { page.own = video; },
			show(texts, onClose) { page.shown = { element: null, texts, onClose }; },
			setPicture(element, text) { Object.assign(page.shown, { element, text }); },
			hide() { page.shown = null; },
		},
		offichatCameraView: {
			show(cameras) { page.cameras = Array.from(cameras, ({ id }) => id); },
			setNames() {},
			place(places) { page.places = places; },
			setSpeaking() {},
		},
		offichatRecorder: {
			start() { page.voices = []; },
			setVoices(voices) { page.voices = [...voices.keys()]; },
			stop() { page.voices = null; page.saved = true; },
		},
		offichatCaptions: {
			start(language, onText) { page.captionInto = onText; },
			stop() { page.captionInto = null; },
		},
		LivekitClient: {
			Room,
			isE2EESupported: () => page.canEncrypt,
			ExternalE2EEKeyProvider: class { async setKey(key) { this.key = key; } },
			RoomEvent: new Proxy({}, { get: (_, name) => name }),
			AudioPresets: {},
			VideoPresets: { h360: {} },
		},
	};
	vm.runInNewContext(source, {
		window,
		URL,
		Worker: class { terminate() {} },
		document: page.document = {
			title: 'Offichat',
			createElement: () => ({ remove() {} }),
			head: { append: (script) => setImmediate(script.onload) },
			body: { append() {} },
		},
		navigator: {},
		localStorage: {
			getItem: (key) => page.stored[key] ?? null,
			setItem(key, value) { page.stored[key] = value; },
		},
		AudioContext: class { currentTime = 0; close() { page.ringing = false; } },
		GainNode: class { gain = { setTargetAtTime() {} }; connect(next) { return next; } },
		OscillatorNode: class { connect(next) { return next; } start() { page.ringing = true; } stop() {} },
		setInterval: () => 1,
		clearInterval() {},
		StereoPannerNode: class { pan = { setTargetAtTime: (value) => { this.value = value; } }; },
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
	assert.deepEqual(page.reports.at(-1), { screens: [] });
	assert.ok(page.reports.some((report) => report.connected));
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
	assert.deepEqual(page.reports.at(-1), {
		connected: false, microphone: false, camera: false, speaking: [], sharing: false, screens: [], watching: 0, popped: false, cameras: [],
	});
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

test('sound is always fetched, and a screen only while we watch it', async () => {
	const page = openPage();
	const socket = await page.enter();
	const [room] = page.rooms;
	const ali = room.meet('2');
	socket.say(hearing({ id: 2, volume: 1 }));
	assert.equal(room.publish(ali, 'microphone').subscribed, true);
	const screen = room.publish(ali, 'screen_share');
	assert.equal(screen.subscribed, false);
	assert.deepEqual(page.reports.at(-1), { screens: [2] });

	page.voice.watch(2, 'Ali', 'Enlarge', 'Close');
	assert.equal(screen.subscribed, true);
	assert.deepEqual(page.reports.at(-1), { watching: 2, popped: false });
	const element = {};
	room.handlers.TrackSubscribed({ kind: 'video', attach: () => element }, screen, ali);
	assert.equal(page.shown.element, element);
	page.shown.onClose();
	assert.equal(screen.subscribed, false);
	assert.equal(page.shown, null);
	assert.deepEqual(page.reports.at(-1), { watching: 0, popped: false });
});

test('walking away from a screen only pauses it, and its end closes it', async () => {
	const page = openPage();
	const socket = await page.enter();
	const [room] = page.rooms;
	const ali = room.meet('2');
	room.publish(ali, 'screen_share');
	assert.deepEqual(page.reports.at(-1), { screens: [] }, 'too far away to see it');
	socket.say(hearing({ id: 2, volume: 1 }));
	page.voice.watch(2, 'Ali', '', '', 'Too far');
	const screen = ali.trackPublications.get('screen_share');
	socket.say(hearing());
	assert.deepEqual(page.reports.at(-1), { screens: [] });
	assert.ok(!page.reports.some((report) => report.watching === 0), 'still watching');
	assert.equal(page.shown.text, 'Too far');
	assert.equal(screen.subscribed, false);

	socket.say(hearing({ id: 2, volume: 0.1 }));
	assert.equal(screen.subscribed, true);
	assert.equal(page.shown.text, '');

	ali.trackPublications.delete('screen_share');
	room.handlers.TrackUnpublished();
	assert.equal(page.shown, null);
	assert.deepEqual(page.reports.slice(-2), [{ watching: 0, popped: false }, { screens: [] }]);
});

test('a screen that is too far away can be opened and waits for us', async () => {
	const page = openPage();
	const socket = await page.enter();
	const [room] = page.rooms;
	const screen = room.publish(room.meet('2'), 'screen_share');
	page.voice.watch(2, 'Ali', '', '', 'Too far');
	assert.equal(page.shown.text, 'Too far');
	assert.equal(screen.subscribed, false);
	socket.say(hearing({ id: 2, volume: 1 }));
	assert.equal(screen.subscribed, true);
});

test('the office hears that we share, and that we stopped', async () => {
	const page = openPage();
	const socket = await page.enter();
	const told = () => socket.sent.filter(({ t }) => t === 'shareScreen').map(({ on }) => on);
	page.voice.shareScreen(true);
	await settle();
	assert.deepEqual(told(), [true]);
	page.rooms[0].handlers.LocalTrackUnpublished({ source: 'screen_share' });
	page.voice.shareScreen(false);
	await settle();
	assert.deepEqual(told(), [true, false]);
});

test('the office hears whose screen we see, and only while we see it', async () => {
	const page = openPage();
	const socket = await page.enter();
	const [room] = page.rooms;
	room.publish(room.meet('2'), 'screen_share');
	const told = () => socket.sent.filter(({ t }) => t === 'watchScreen').map(({ id }) => id);
	page.voice.watch(2, 'Ali', '', '', '');
	assert.deepEqual(told(), [], 'too far away');
	socket.say(hearing({ id: 2, volume: 1 }));
	assert.deepEqual(told(), [2]);
	socket.say(hearing());
	assert.deepEqual(told(), [2, undefined]);
	socket.say(hearing({ id: 2, volume: 1 }));
	page.voice.watch(0);
	assert.deepEqual(told(), [2, undefined, 2, undefined]);
});

test('the screen can be changed while sharing, with its sound', async () => {
	const page = openPage();
	await page.enter();
	const self = page.rooms[0].localParticipant;
	const publications = {};
	const track = (kind, raw) => ({
		kind, mediaStreamTrack: raw, attachedElements: [], stop() { this.stopped = true; },
		attach() { this.attachedElements.push({}); return this.attachedElements[0]; },
		async replaceTrack(next) { this.mediaStreamTrack = next; },
		async unmute() {},
	});
	self.getTrackPublication = (source) => publications[source];
	self.publishTrack = async (added) => { publications.screen_share_audio = { track: added, isMuted: false }; };
	self.unpublishTrack = async () => { delete publications.screen_share_audio; };
	publications.screen_share = { track: track('video', 'one') };
	let offered = [track('video', 'two'), track('audio', 'film')];
	self.createScreenTracks = async () => offered;
	await page.voice.changeScreen();
	assert.equal(publications.screen_share.track.mediaStreamTrack, 'two');
	assert.ok(page.own, 'we see it too');
	assert.equal(page.reports.at(-1).screenSound, 'on');
	offered = [track('video', 'three')];
	await page.voice.changeScreen();
	assert.equal(publications.screen_share.track.mediaStreamTrack, 'three');
	assert.equal(page.reports.at(-1).screenSound, 'none');

	const late = [track('video', 'four')];
	self.createScreenTracks = async () => {
		delete publications.screen_share;
		return late;
	};
	await page.voice.changeScreen();
	assert.ok(late[0].stopped, 'sharing ended while choosing');
});

test('ending our screen is not a microphone problem, and closing the question is no error', async () => {
	const page = openPage();
	await page.enter();
	page.voice.setMicrophone(true);
	await settle();
	page.voice.shareScreen(true);
	await settle();
	assert.deepEqual(page.reports.at(-1), { sharing: true });
	page.rooms[0].handlers.LocalTrackUnpublished({ source: 'screen_share' });
	assert.deepEqual(page.reports.at(-1), { sharing: false });

	const refuse = (message) => async () => {
		throw Object.assign(new Error(message), { name: 'NotAllowedError' });
	};
	const before = page.reports.length;
	page.screen = refuse('Permission denied');
	page.voice.shareScreen(true);
	await settle();
	assert.equal(page.reports.length, before);
	page.screen = refuse('Permission denied by system');
	page.voice.shareScreen(true);
	await settle();
	assert.deepEqual(page.reports.at(-1), { error: 'screen_blocked' });
});

test('losing the server while sharing says so', async () => {
	const page = openPage();
	const socket = await page.enter();
	page.voice.shareScreen(true);
	await settle();
	socket.dispatchEvent(new Event('close'));
	assert.ok(!page.reports.some((report) => report.error), 'the game is not back yet');
	await page.enter();
	assert.ok(page.reports.some((report) => report.error === 'screen_lost'));
});

test('cameras of the people around us are shown, and ours too', async () => {
	const page = openPage();
	const socket = await page.enter();
	const [room] = page.rooms;
	const ali = room.meet('2');
	const camera = room.publish(ali, 'camera');
	camera.track = {};
	assert.equal(camera.subscribed, true);
	assert.deepEqual(page.cameras, [], 'too far away');
	socket.say(hearing({ id: 2, volume: 1 }));
	assert.deepEqual(page.cameras, ['2']);

	page.voice.setCamera(true);
	await settle();
	assert.deepEqual(page.reports.slice(-2), [{ camera: true }, { cameras: [1, 2] }]);
	assert.deepEqual(page.cameras, ['1', '2']);

	camera.isMuted = true;
	room.handlers.TrackMuted();
	assert.deepEqual(page.cameras, ['1'], 'Ali turned it off');
	room.handlers.LocalTrackUnpublished({ source: 'camera' });
	assert.deepEqual(page.reports.at(-1), { camera: false, error: 'camera_failed' });
});

test('volume per person comes on top of the distance and is remembered', async () => {
	const page = openPage();
	const socket = await page.enter();
	const ali = page.rooms[0].meet('2');
	socket.say(hearing({ id: 2, volume: 0.5, pan: 0 }));
	page.voice.setPersonVolume(2, 0.4);
	assert.equal(ali.volume, 0.2);

	const later = openPage(page.stored);
	const laterSocket = await later.enter();
	const again = later.rooms[0].meet('2');
	laterSocket.say(hearing({ id: 2, volume: 1, pan: 0 }));
	assert.equal(again.volume, 0.4);
});

test('left and right only when wanted', async () => {
	const page = openPage();
	page.voice.setPreference('stereo', true);
	const socket = await page.enter();
	const [room] = page.rooms;
	const ali = room.meet('2');
	const sound = room.publish(ali, 'microphone');
	const track = { kind: 'audio', attach: () => ({}), setWebAudioPlugins(nodes) { this.nodes = nodes; } };
	sound.track = track;
	socket.say(hearing({ id: 2, volume: 1, pan: -1 }));
	room.handlers.TrackSubscribed(track, sound, ali);
	assert.equal(track.nodes[0].value, -0.8);
	socket.say(hearing({ id: 2, volume: 1, pan: 0.5 }));
	assert.equal(track.nodes[0].value, 0.4);
});

test('the sound of a screen is only fetched while watching, and is as loud as we want it', async () => {
	const page = openPage();
	const socket = await page.enter();
	const [room] = page.rooms;
	const ali = room.meet('2');
	const picture = room.publish(ali, 'screen_share');
	const sound = room.publish(ali, 'screen_share_audio');
	socket.say(hearing({ id: 2, volume: 0.5 }));
	assert.equal(sound.subscribed, false);
	assert.equal(ali.screenVolume, 0.7);
	page.voice.setScreenVolume(0.3);
	assert.deepEqual([ali.screenVolume, ali.volume], [0.3, 0.5]);
	page.voice.watch(2, 'Ali', '', '');
	assert.ok(picture.subscribed && sound.subscribed);
	page.voice.watch(0);
	assert.ok(!picture.subscribed && !sound.subscribed);
});

test('no fourth screen in the same place', async () => {
	const page = openPage();
	const socket = await page.enter();
	for (const id of ['2', '3', '4']) {
		page.rooms[0].publish(page.rooms[0].meet(id), 'screen_share');
	}
	socket.say(hearing({ id: 2, volume: 1 }, { id: 3, volume: 1 }, { id: 4, volume: 1 }));
	page.voice.shareScreen(true);
	await settle();
	assert.deepEqual(page.reports.at(-1), { error: 'screen_limit' });
	socket.say(hearing({ id: 2, volume: 1 }));
	page.voice.shareScreen(true);
	await settle();
	assert.deepEqual(page.reports.at(-1), { sharing: true });
});

test('a camera that should be blurred starts blurred, or not at all', async () => {
	const page = openPage({ 'offichat.voice': '{"blur":true}' });
	await page.enter();
	page.voice.setCamera(true);
	await settle();
	await settle();
	assert.equal(page.cameraOptions, undefined, 'the blur did not load, so the camera stayed off');
	assert.ok(page.reports.some((report) => report.error === 'blur_failed'));
	assert.deepEqual(page.cameras, []);
});

test('someone we hear does not always hear us', async () => {
	const page = openPage();
	const socket = await page.enter();
	const [room] = page.rooms;
	const boss = room.meet('2');
	socket.say('{"t":"hearing","people":[{"id":2,"volume":1,"pan":0}],"heardBy":[3]}');
	assert.equal(boss.volume, 1);
	assert.deepEqual(room.log.at(-1), ['allow', false, '3']);
});

test('a call rings, and the tab says who it is', async () => {
	const page = openPage();
	const socket = page.open();
	page.voice.setNames('{"2":"Ali"}');
	socket.say('{"t":"call","state":"ringing","with":2}');
	assert.equal(page.ringing, true);
	assert.match(page.document.title, /Ali/);
	socket.say('{"t":"call","state":"active","with":2}');
	assert.equal(page.ringing, false);
	assert.equal(page.document.title, 'Offichat');
	socket.say('{"t":"call","state":"calling","with":2}');
	assert.equal(page.ringing, true);
	socket.dispatchEvent(new Event('close'));
	assert.equal(page.ringing, false);
});

test('everything is encrypted with the key of our server, or there is no voice', async () => {
	const page = openPage();
	await page.enter();
	assert.equal(page.rooms[0].options.encryption.keyProvider.key, 'for us only');

	const old = openPage();
	old.canEncrypt = false;
	await old.enter();
	assert.equal(old.rooms.length, 0);
	assert.deepEqual(old.reports.at(-1), { connected: false, error: 'voice_unsupported' });
});

test('only people who said yes are in a recording, and only until they take it back', async () => {
	const page = openPage();
	const socket = await page.enter();
	const [room] = page.rooms;
	for (const id of ['2', '3']) {
		room.publish(room.meet(id), 'microphone').track = { mediaStreamTrack: id, detach: () => [] };
	}
	socket.say(hearing({ id: 2, volume: 1 }, { id: 3, volume: 1 }));
	page.voice.setRecording(true);
	assert.deepEqual(socket.sent, [{ t: 'record', on: true }]);
	assert.deepEqual(page.voices, ['1']);
	socket.say('{"t":"recordingAllowed","id":2,"allow":true}');
	assert.deepEqual(page.voices, ['1', '2']);
	assert.deepEqual(page.reports.at(-1), { recorded: [2] });
	socket.say('{"t":"recordingAllowed","id":2,"allow":false}');
	assert.deepEqual(page.voices, ['1']);
	socket.say('{"t":"recordingAllowed","id":2,"allow":true}');
	page.voice.setRecording(false);
	page.voice.setRecording(true);
	assert.deepEqual(page.voices, ['1'], 'the next one needs a new yes');
	socket.dispatchEvent(new Event('close'));
	assert.ok(page.saved, 'losing the server keeps what there is');
});

test('captions only run while they are wanted and the microphone is on', async () => {
	const page = openPage();
	const socket = await page.enter();
	page.voice.setMicrophone(true);
	await settle();
	assert.ok(!page.captionInto, 'nobody asked for them');
	page.voice.setPreference('captions', true);
	page.captionInto('good morning', true);
	assert.deepEqual(socket.sent, [{ t: 'caption', text: 'good morning', final: true }]);
	page.voice.setMicrophone(false);
	await settle();
	assert.ok(!page.captionInto);
});
