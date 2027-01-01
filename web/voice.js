// Voice in the browser. It runs beside the game and not in it, because browsers stop the game's loop while
// the tab is hidden, and people keep talking while they work in another tab.
//
// The server decides who hears whom. It says so on the game's own WebSocket, which this file listens to as
// well. The sound goes through a LiveKit media server. autoload/voice.gd is the game's side of this.
//
// Shared screens and cameras take the same way and follow the same rule. screen_view.js and
// camera_view.js show them. recorder.js and captions.js do what their names say.
window.offichatVoice = (function () {
	'use strict';

	const LIVEKIT = 'vendor/livekit-client-2.26.3.js';
	const ENCRYPTION = 'vendor/livekit-client-2.26.3.e2ee.worker.js';
	const BLUR = 'vendor/background-blur-0.9.1/';
	// More would be a lot of traffic, and nobody can follow them.
	const MOST_SCREENS = 3;
	// What matters most in the picture of our screen. No width means all there is.
	const SCREEN_QUALITIES = {
		text: { hint: 'detail', frames: 15, bitrate: 3_000_000, keep: 'maintain-resolution' },
		balanced: { hint: '', width: 1920, height: 1080, frames: 30, bitrate: 4_000_000, keep: 'balanced' },
		smooth: { hint: 'motion', width: 1280, height: 720, frames: 60, bitrate: 4_000_000, keep: 'maintain-framerate' },
	};
	const PASS = '{"t":"voicePass"';
	const HEARING = '{"t":"hearing"';
	const CALL = '{"t":"call"';
	const RECORDING_ALLOWED = '{"t":"recordingAllowed"';
	// What LiveKit calls them.
	const DEVICES = {
		microphone: { isEnabled: 'isMicrophoneEnabled', setEnabled: 'setMicrophoneEnabled' },
		camera: { isEnabled: 'isCameraEnabled', setEnabled: 'setCameraEnabled' },
	};

	let report = () => {};
	// The game's connection to the server.
	let server = null;
	let room = null;
	const loading = {};
	// Whose cameras are shown, as we last said it to Godot.
	let onCamera = [];
	// The one that we turned off ourselves.
	let endedCamera = null;
	// Only while the sound goes through a mixer, see needsMixer.
	let mixer = null;
	// Encrypts and decrypts beside the page.
	let encrypter = null;
	// Raised whenever we join or leave, so that a slow join notices that it is no longer wanted.
	let visit = 0;
	// Our microphone and camera: whether we want them on, and the change that is still going on.
	const wanted = { microphone: false, camera: false };
	const deviceWork = { microphone: Promise.resolve(), camera: Promise.resolve() };
	let deafened = false;
	// Whether losing the server ended our sharing. The browser doesn't let us start again by ourselves.
	let lostScreen = false;
	// The id of the person whose screen we watch, and what the window around it says.
	let watched = '';
	let watchedTexts = {};
	// Whether we are close enough to get its picture, and what the office knows about our own screen.
	let isWatchedNear = false;
	let isSharing = false;
	// Whose screen the office knows that we see right now.
	let toldWatched = '';
	// Person id to {volume, pan} of everyone we hear, and the ids of those who may hear us.
	let hearing = new Map();
	let heardBy = [];
	// What the person chose, kept in this browser. Volumes are by person id.
	const preferences = {
		pushToTalk: false, stereo: false, blur: false, captions: false, volumes: {},
		screenVolume: 0.7, screenSound: true, screenQuality: 'text', ...load('offichat.voice'),
	};
	const chosenDevices = { audioinput: '', audiooutput: '', videoinput: '' };

	function load(key) {
		try {
			return JSON.parse(localStorage.getItem(key)) ?? {};
		} catch {
			return {};
		}
	}

	function savePreferences() {
		localStorage.setItem('offichat.voice', JSON.stringify(preferences));
	}

	// --- What the server says --------------------------------------------------------------------

	const BrowserWebSocket = window.WebSocket;
	window.WebSocket = class extends BrowserWebSocket {
		constructor(...args) {
			super(...args);
			if (new URL(this.url).pathname !== '/ws' || new URL(this.url).host !== window.location.host) {
				return;
			}
			this.addEventListener('message', (event) => {
				if (typeof event.data !== 'string') {
					return;
				}
				server = this;
				if (event.data.startsWith(PASS)) {
					join(JSON.parse(event.data));
				} else if (event.data.startsWith(HEARING)) {
					setHearing(JSON.parse(event.data));
				} else if (event.data.startsWith(RECORDING_ALLOWED)) {
					allowInRecording(JSON.parse(event.data));
				} else if (event.data.startsWith(CALL)) {
					ring(JSON.parse(event.data));
				}
			});
			// Without the server nobody knows who may hear us. The game joins again when it is back.
			this.addEventListener('close', () => {
				lostScreen ||= Boolean(room?.localParticipant.isScreenShareEnabled);
				disconnect();
				ring({ state: 'ended' });
			});
		}
	};

	function setHearing(message) {
		hearing = new Map(message.people.map((person) => [String(person.id), person]));
		heardBy = message.heardBy.map(String);
		applyHearing();
	}

	function applyHearing() {
		if (!room) {
			return;
		}
		// The media server enforces this: anyone who isn't on the list can't get our sound or pictures at all.
		room.localParticipant.setTrackSubscriptionPermissions(
			false, heardBy.map((id) => ({ participantIdentity: id, allowAll: true })));
		report({ heardBy: heardBy.map(Number) });
		room.remoteParticipants.forEach(applyVolume);
		reportSpeaking();
		reportScreens();
		reportCameras();
		updateRecording();
	}

	function applyVolume(participant) {
		const heard = hearing.get(participant.identity);
		const own = preferences.volumes[participant.identity] ?? 1;
		const volume = deafened || !heard ? 0 : heard.volume * own;
		participant.setVolume(volume);
		// Like a film that we watch: as loud as we want it, however far away the person is.
		participant.setVolume(deafened || !heard ? 0 : preferences.screenVolume, 'screen_share_audio');
		const panner = participant.getTrackPublication('microphone')?.track?.offichatPanner;
		if (panner && heard) {
			// Never fully to one side, which nobody is used to from real rooms.
			panner.pan.setTargetAtTime((heard.pan ?? 0) * 0.8, mixer.currentTime, 0.05);
		}
	}

	// --- The connection to the media server ------------------------------------------------------

	/** Everything but screens and their sound, which wait until somebody watches them. */
	function fetchTrack(publication) {
		if (!publication.source.startsWith('screen_share')) {
			publication.setSubscribed(true);
		}
	}

	function loadScript(path) {
		loading[path] ??= new Promise((resolve, reject) => {
			const script = document.createElement('script');
			script.src = path;
			script.onload = resolve;
			script.onerror = () => {
				delete loading[path];
				script.remove();
				reject(new Error(`${path} did not load`));
			};
			document.head.append(script);
		});
		return loading[path];
	}

	async function join(pass) {
		disconnect();
		const thisVisit = visit;
		let mine = null;
		try {
			await loadScript(LIVEKIT);
			if (thisVisit !== visit) {
				return;
			}
			if (!window.LivekitClient.isE2EESupported()) {
				// The media server must never get anything that it could listen to.
				report({ connected: false, error: 'voice_unsupported' });
				return;
			}
			const keyProvider = new window.LivekitClient.ExternalE2EEKeyProvider();
			await keyProvider.setKey(pass.key);
			if (thisVisit !== visit) {
				return;
			}
			mine = createRoom(keyProvider);
			room = mine;
			// Before connecting, so that there is no moment at which everyone could hear us.
			applyHearing();
			await mine.setE2EEEnabled(true);
			if (thisVisit !== visit) {
				return;
			}
			// See fetchTrack.
			await mine.connect(pass.url, pass.token, { autoSubscribe: false });
			if (thisVisit !== visit) {
				mine.disconnect();
				return;
			}
			// LiveKit repairs short breaks by itself, so this one is final.
			mine.on(window.LivekitClient.RoomEvent.Disconnected, () => {
				if (mine === room) {
					disconnect();
					report({ connected: false, error: 'voice_lost' });
				}
			});
			// Nobody announces what was there before us.
			mine.remoteParticipants.forEach((participant) => {
				applyVolume(participant);
				participant.trackPublications.forEach(fetchTrack);
			});
			report({ connected: true });
			if (lostScreen) {
				lostScreen = false;
				report({ error: 'screen_lost' });
			}
			reportScreens();
			reportCameras();
			updateDevice('microphone');
			updateDevice('camera');
			startSound();
		} catch (error) {
			console.error('Voice:', error);
			if (thisVisit === visit) {
				disconnect();
				report({ connected: false, error: 'voice_failed' });
			}
		}
	}

	function createRoom(keyProvider) {
		const { Room, RoomEvent, AudioPresets, VideoPresets } = window.LivekitClient;
		mixer = needsMixer() ? new AudioContext() : null;
		encrypter = new Worker(ENCRYPTION);
		const created = new Room({
			encryption: { keyProvider, worker: encrypter },
			webAudioMix: mixer ? { audioContext: mixer } : false,
			// Send and fetch pictures only as large as they are shown, and none at all if nobody looks.
			adaptiveStream: true,
			dynacast: true,
			audioCaptureDefaults: chosenDevices.audioinput ? { deviceId: chosenDevices.audioinput } : {},
			// The pictures are small, so more would be wasted.
			videoCaptureDefaults: {
				resolution: VideoPresets.h360.resolution,
				...(chosenDevices.videoinput ? { deviceId: chosenDevices.videoinput } : {}),
			},
			audioOutput: chosenDevices.audiooutput ? { deviceId: chosenDevices.audiooutput } : {},
			publishDefaults: { audioPreset: AudioPresets.speech },
		});
		created.on(RoomEvent.TrackPublished, (publication, participant) => {
			fetchTrack(publication);
			if (publication.source === 'screen_share_audio' && participant.identity === watched && isWatchedNear) {
				publication.setSubscribed(true);
			}
			reportScreens();
		});
		for (const event of ['TrackUnpublished', 'ParticipantDisconnected', 'TrackMuted', 'TrackUnmuted']) {
			created.on(RoomEvent[event], () => {
				reportScreens();
				reportCameras();
			});
		}
		created.on(RoomEvent.TrackSubscribed, (track, publication, participant) => {
			if (publication.source === 'camera') {
				reportCameras();
				return;
			}
			if (track.kind === 'audio' && mixer && preferences.stereo) {
				track.offichatPanner = new StereoPannerNode(mixer);
				track.setWebAudioPlugins([track.offichatPanner]);
				applyVolume(participant);
			}
			const element = track.attach();
			if (track.kind === 'audio') {
				element.hidden = true;
				document.body.append(element);
				updateRecording();
			} else if (participant.identity === watched) {
				for (const event of ['enterpictureinpicture', 'leavepictureinpicture']) {
					element.addEventListener?.(event, () => report({ popped: event.startsWith('enter') }));
				}
				window.offichatScreenView.setPicture(element);
			}
		});
		created.on(RoomEvent.TrackUnsubscribed, (track) => track.detach().forEach((element) => element.remove()));
		created.on(RoomEvent.ParticipantConnected, applyVolume);
		created.on(RoomEvent.ActiveSpeakersChanged, reportSpeaking);
		// The browser ended the microphone or camera itself: it was unplugged, or the permission was taken back.
		created.on(RoomEvent.LocalTrackUnpublished, (publication) => {
			if (created !== room) {
				return;
			}
			if (publication.source === 'screen_share') {
				// Also when it was stopped with the browser's own button.
				reportOwnScreen();
				tellSharing(false);
			} else if (publication.source === 'screen_share_audio') {
				reportOwnScreen();
			} else if (wanted[publication.source] && publication !== endedCamera) {
				wanted[publication.source] = false;
				report({ [publication.source]: false, error: `${publication.source}_failed` });
				reportCameras();
			}
		});
		return created;
	}

	/**
	 * iPhones ignore the volume of an audio element, so there the sound has to go through a mixer. Left and
	 * right need it too. Elsewhere it stays out, because browsers remove echo best without it.
	 */
	function needsMixer() {
		if (preferences.stereo) {
			return true;
		}
		const probe = document.createElement('audio');
		probe.volume = 0.5;
		return probe.volume !== 0.5;
	}

	function disconnect() {
		visit += 1;
		hearing = new Map();
		heardBy = [];
		const old = room;
		setRecording(false);
		room = null;
		updateCaptions();
		watched = '';
		isSharing = false;
		toldWatched = '';
		window.offichatScreenView.hide();
		window.offichatScreenView.setOwn(null);
		window.offichatCameraView.show([]);
		if (old) {
			old.remoteParticipants.forEach((participant) => participant.trackPublications.forEach(
				(publication) => publication.track?.detach().forEach((element) => element.remove())));
			old.disconnect();
			mixer?.close();
			mixer = null;
			encrypter.terminate();
			encrypter = null;
			report({ connected: false, microphone: false, camera: false, speaking: [], sharing: false, screens: [], watching: 0, popped: false, cameras: [] });
		}
	}

	// Browsers may hold sound back until the person touches the page.
	function startSound() {
		if (room && !room.canPlaybackAudio) {
			room.startAudio().catch(() => {});
		}
	}
	window.addEventListener('pointerup', startSound, true);
	window.addEventListener('keydown', startSound, true);

	function reportSpeaking() {
		if (!room) {
			return;
		}
		const self = room.localParticipant.identity;
		const speaking = room.activeSpeakers
			.map((participant) => participant.identity)
			.filter((id) => id === self || (hearing.has(id) && !deafened));
		window.offichatCameraView.setSpeaking(speaking);
		report({ speaking: speaking.map(Number) });
	}

	// --- Calls -----------------------------------------------------------------------------------

	let names = {};
	let stopRinging = null;

	/** Here and not in the game, so that a call is noticed while the person is in another tab. */
	function ring({ state, with: id }) {
		stopRinging?.();
		stopRinging = null;
		if (state !== 'ringing' && state !== 'calling') {
			return;
		}
		const isForUs = state === 'ringing';
		const title = document.title;
		if (isForUs) {
			document.title = `\u{1F4DE} ${names[id] ?? ''}`;
		}
		const context = new AudioContext();
		const playTones = () => {
			for (const [start, frequency] of isForUs ? [[0, 660], [0.2, 880], [0.4, 660], [0.6, 880]] : [[0, 440]]) {
				const loudness = new GainNode(context, { gain: 0 });
				const from = context.currentTime + start;
				const length = isForUs ? 0.18 : 0.8;
				loudness.gain.setTargetAtTime(isForUs ? 0.15 : 0.04, from, 0.01);
				loudness.gain.setTargetAtTime(0, from + length - 0.05, 0.02);
				const tone = new OscillatorNode(context, { frequency });
				tone.connect(loudness).connect(context.destination);
				tone.start(from);
				tone.stop(from + length + 0.1);
			}
		};
		playTones();
		const timer = setInterval(playTones, isForUs ? 2000 : 3000);
		stopRinging = () => {
			clearInterval(timer);
			context.close();
			document.title = title;
		};
	}

	// --- Screens ---------------------------------------------------------------------------------

	function screenOf(id) {
		return room?.remoteParticipants.get(id)?.getTrackPublication('screen_share');
	}

	function fetchScreen(id, on) {
		screenOf(id)?.setSubscribed(on);
		room?.remoteParticipants.get(id)?.getTrackPublication('screen_share_audio')?.setSubscribed(on);
	}

	function tellServer(message) {
		if (server?.readyState === window.WebSocket.OPEN) {
			server.send(JSON.stringify(message));
		}
	}

	/** Everyone in the office sees who shares, also those who can't watch it from where they are. */
	function tellSharing(on) {
		report({ sharing: on });
		if (on !== isSharing) {
			tellServer({ t: 'shareScreen', on });
		}
		isSharing = on;
	}

	/** And who watches, but only while we get the picture. */
	function tellWatching() {
		const now = isWatchedNear ? watched : '';
		if (now !== toldWatched) {
			toldWatched = now;
			tellServer(now ? { t: 'watchScreen', id: Number(now) } : { t: 'watchScreen' });
		}
	}

	/**
	 * Tells the game whose screens we could watch from here. Out of reach the window stays and waits, so that
	 * a few steps don't end it. It only closes when the sharing is over.
	 */
	function reportScreens() {
		if (!room) {
			return;
		}
		const screens = [...hearing.keys()].filter(screenOf);
		if (watched) {
			if (!screenOf(watched)) {
				watch('');
			} else if (isWatchedNear !== screens.includes(watched)) {
				isWatchedNear = !isWatchedNear;
				fetchScreen(watched, isWatchedNear);
				window.offichatScreenView.setPicture(null, isWatchedNear ? '' : watchedTexts.away);
				report({ popped: false });
				tellWatching();
			}
		}
		report({ screens: screens.map(Number) });
	}

	function watch(id, texts) {
		if (id === watched) {
			return;
		}
		fetchScreen(watched, false);
		window.offichatScreenView.hide();
		watched = screenOf(id) ? id : '';
		watchedTexts = texts;
		if (watched) {
			isWatchedNear = hearing.has(watched);
			window.offichatScreenView.show(texts, () => watch(''));
			window.offichatScreenView.setPicture(null, isWatchedNear ? '' : texts.away);
			fetchScreen(watched, isWatchedNear);
		}
		tellWatching();
		report({ watching: Number(watched), popped: false });
	}

	function captureOptions() {
		const { hint, width = 0, height = 0, frames } = SCREEN_QUALITIES[preferences.screenQuality];
		return {
			...(hint ? { contentHint: hint } : {}),
			resolution: { width, height, frameRate: frames },
			audio: preferences.screenSound && {
				echoCancellation: false, noiseSuppression: false, autoGainControl: false,
				// Or people would hear themselves, when the sound of the whole computer is shared.
				restrictOwnAudio: true,
			},
			systemAudio: preferences.screenSound ? 'include' : 'exclude',
			// Sharing this very page would play everyone's voices back to them.
			selfBrowserSurface: 'exclude',
		};
	}

	function ownScreen(source = 'screen_share') {
		return room?.localParticipant.getTrackPublication(source);
	}

	/** Shows it to us as well, and tells the game what it is and whether its sound goes along. */
	function reportOwnScreen() {
		const track = ownScreen()?.track;
		if (track?.attachedElements?.length === 0) {
			const video = track.attach();
			video.muted = true;
			window.offichatScreenView.setOwn(video);
		} else if (!track) {
			window.offichatScreenView.setOwn(null);
		}
		const sound = ownScreen('screen_share_audio');
		report({
			surface: track?.mediaStreamTrack?.getSettings?.().displaySurface ?? '',
			screenSound: !sound?.track ? 'none' : sound.isMuted ? 'off' : 'on',
		});
	}

	/** Also works while we share. */
	async function applyScreenQuality() {
		const track = ownScreen()?.track;
		if (!track?.sender) {
			return;
		}
		const { hint, width = 7680, height = 4320, frames, bitrate, keep } = SCREEN_QUALITIES[preferences.screenQuality];
		track.mediaStreamTrack.contentHint = hint;
		await track.mediaStreamTrack.applyConstraints({
			width: { max: width }, height: { max: height }, frameRate: { max: frames },
		});
		const parameters = track.sender.getParameters();
		parameters.degradationPreference = keep;
		parameters.encodings.forEach((encoding, i) => {
			encoding.maxFramerate = frames;
			// The smaller pictures before it are for people who see it small.
			if (i === parameters.encodings.length - 1) {
				encoding.maxBitrate = bitrate;
			}
		});
		await track.sender.setParameters(parameters);
	}

	function reportScreenError(error) {
		// Closing the browser's question is an answer too, and not a mistake. When the computer itself
		// forbids it, browsers say "by system".
		if (error?.name === 'NotAllowedError' && !/system/i.test(error.message)) {
			return;
		}
		console.warn('Voice:', error);
		report({ error: error?.name === 'NotAllowedError' ? 'screen_blocked' : 'screen_failed' });
	}

	/** Shares something else without a break, so that those who watch stay. */
	async function changeScreen() {
		const current = room;
		const video = ownScreen()?.track;
		if (!video) {
			return;
		}
		try {
			const self = current.localParticipant;
			const tracks = await self.createScreenTracks(captureOptions());
			if (current !== room || ownScreen()?.track !== video) {
				// It ended while we were choosing.
				tracks.forEach((track) => track.stop());
				return;
			}
			const newSound = tracks.find((track) => track.kind === 'audio');
			const sound = ownScreen('screen_share_audio')?.track;
			await video.replaceTrack(tracks.find((track) => track.kind === 'video').mediaStreamTrack, false);
			if (newSound && sound) {
				await sound.replaceTrack(newSound.mediaStreamTrack, false);
				await sound.unmute();
			} else if (newSound) {
				await self.publishTrack(newSound, { audioPreset: window.LivekitClient.AudioPresets.musicStereo });
			} else if (sound) {
				await self.unpublishTrack(sound);
			}
			await applyScreenQuality();
		} catch (error) {
			reportScreenError(error);
		}
		reportOwnScreen();
	}

	async function setScreenSound(on) {
		const sound = ownScreen('screen_share_audio');
		await (on ? sound?.unmute() : sound?.mute());
		reportOwnScreen();
	}

	async function shareScreen(on) {
		const current = room;
		if (!current) {
			return;
		}
		if (on && [...hearing.keys()].filter(screenOf).length >= MOST_SCREENS) {
			report({ error: 'screen_limit' });
			return;
		}
		try {
			const { frames, bitrate } = SCREEN_QUALITIES[preferences.screenQuality];
			// The browser asks which screen or window it should be, and offers its sound where it can.
			await current.localParticipant.setScreenShareEnabled(on, captureOptions(), {
				audioPreset: window.LivekitClient.AudioPresets.musicStereo,
				screenShareEncoding: { maxBitrate: bitrate, maxFramerate: frames },
			});
			if (current === room) {
				reportOwnScreen();
				tellSharing(current.localParticipant.isScreenShareEnabled);
				await applyScreenQuality();
			}
		} catch (error) {
			reportScreenError(error);
		}
	}

	// --- Cameras ---------------------------------------------------------------------------------

	/** Shows our own camera and those of the people around us. */
	function reportCameras() {
		if (!room) {
			return;
		}
		const people = [room.localParticipant, ...[...hearing.keys()].map((id) => room.remoteParticipants.get(id))];
		const cameras = people.flatMap((person) => {
			const camera = person?.getTrackPublication('camera');
			return camera?.track && !camera.isMuted
				? [{ id: person.identity, track: camera.track, isOwn: person === room.localParticipant }]
				: [];
		});
		window.offichatCameraView.show(cameras);
		const ids = cameras.map(({ id }) => Number(id));
		if (String(ids) !== String(onCamera)) {
			onCamera = ids;
			report({ cameras: ids });
		}
	}

	/** The background is blurred on this computer, before the picture goes anywhere. */
	async function applyBlur() {
		const camera = room?.localParticipant.getTrackPublication('camera')?.track;
		if (!camera || preferences.blur === Boolean(camera.getProcessor())) {
			return;
		}
		if (!preferences.blur) {
			await camera.stopProcessor();
			return;
		}
		await camera.setProcessor(await createBlur());
	}

	async function createBlur() {
		try {
			await loadScript(`${BLUR}background-blur.js`);
			if (!window.OffichatBlur.supportsBackgroundProcessors()) {
				throw new Error('This browser cannot blur the background');
			}
			const folder = new URL(BLUR, window.location.href).href;
			return window.OffichatBlur.BackgroundBlur(12, undefined, undefined, {
				assetPaths: {
					tasksVisionFileSet: folder.replace(/\/$/, ''),
					modelAssetPath: `${folder}selfie_segmenter.bin`,
				},
			});
		} catch (error) {
			throw Object.assign(new Error(error.message), { name: 'BlurError' });
		}
	}

	// --- Our own microphone and camera ----------------------------------------------------------------------

	/** One change at a time, because asking for permission can take as long as the person likes. */
	function updateDevice(kind) {
		const { isEnabled, setEnabled } = DEVICES[kind];
		deviceWork[kind] = deviceWork[kind].then(async () => {
			const current = room;
			if (!current || current.localParticipant[isEnabled] === wanted[kind]) {
				return;
			}
			try {
				if (kind === 'camera') {
					await switchCamera(current.localParticipant, wanted.camera);
				} else {
					await current.localParticipant[setEnabled](wanted[kind]);
				}
				if (current === room && current.localParticipant[isEnabled] === wanted[kind]) {
					report({ [kind]: wanted[kind] });
				}
			} catch (error) {
				console.warn('Voice:', error);
				wanted[kind] = false;
				if (current === room) {
					report({ [kind]: false, error: deviceError(kind, error) });
				}
			}
			reportCameras();
			updateRecording();
			updateCaptions();
		});
	}

	async function switchCamera(self, on) {
		if (on) {
			// Blurred from the first picture on, so that nobody sees the room for a moment.
			await self.setCameraEnabled(true, preferences.blur ? { processor: await createBlur() } : undefined);
			return;
		}
		// Only muted, it would come back with the blur that it had, whatever was chosen since.
		const publication = self.getTrackPublication('camera');
		endedCamera = publication;
		await self.unpublishTrack(publication.track);
	}

	function deviceError(kind, error) {
		switch (error?.name) {
			case 'BlurError':
				return 'blur_failed';
			case 'NotAllowedError':
				return `${kind}_blocked`;
			case 'NotFoundError':
				return `${kind}_missing`;
			default:
				return `${kind}_failed`;
		}
	}

	// The desktop app has a key that works in front of other programs too, see desktop/preload.js.
	let isTalkKeyDown = false;
	window.offichatDesktop?.onTalkKey((isDown) => {
		isTalkKeyDown = isDown;
		report({ talkKey: isDown });
	});

	// While another window is in front we don't see the key being let go.
	window.addEventListener('blur', () => {
		if (!isTalkKeyDown && preferences.pushToTalk && wanted.microphone) {
			wanted.microphone = false;
			updateDevice('microphone');
		}
	});

	// --- Captions --------------------------------------------------------------------------------

	let language = 'en-US';

	/** While our microphone is on, others can read what we say. */
	function updateCaptions() {
		if (!preferences.captions || !room?.localParticipant.isMicrophoneEnabled) {
			window.offichatCaptions.stop();
			return;
		}
		window.offichatCaptions.start(language, (text, final) => {
			server.send(JSON.stringify({ t: 'caption', text: text.slice(-300), final }));
			report({ caption: { text, final } });
		}, () => {
			preferences.captions = false;
			savePreferences();
			report({ captions: false, error: 'captions_failed' });
		});
	}

	// --- Recording -------------------------------------------------------------------------------

	let recording = false;
	// The ids of the people who said yes to this recording.
	const allowed = new Set();

	function setRecording(on) {
		if (on === recording || (on && !room)) {
			return;
		}
		recording = on;
		allowed.clear();
		if (on) {
			window.offichatRecorder.start();
			updateRecording();
		} else {
			window.offichatRecorder.stop();
		}
		if (server?.readyState === BrowserWebSocket.OPEN) {
			server.send(JSON.stringify({ t: 'record', on }));
		}
		report({ recording: on, recorded: [] });
	}

	function allowInRecording({ id, allow }) {
		if (allow) {
			allowed.add(String(id));
		} else {
			allowed.delete(String(id));
		}
		updateRecording();
		report({ recorded: [...allowed].map(Number) });
	}

	/** Our own voice, and those of the people we hear who allowed it. */
	function updateRecording() {
		if (!recording || !room) {
			return;
		}
		const people = [...allowed].filter((id) => hearing.has(id)).map((id) => room.remoteParticipants.get(id));
		const voices = new Map();
		for (const person of [room.localParticipant, ...people]) {
			const track = person?.getTrackPublication('microphone')?.track?.mediaStreamTrack;
			if (track) {
				voices.set(person.identity, track);
			}
		}
		window.offichatRecorder.setVoices(voices);
	}

	// --- Trying the microphone ---------------------------------------------------------------------

	let stopTest = null;

	/** Plays our own microphone back a moment later, and reports how loud it is. */
	async function testMicrophone(on) {
		stopTest?.();
		stopTest = null;
		if (!on) {
			return;
		}
		let isWanted = true;
		let stream = null;
		let context = null;
		let timer = 0;
		const stop = () => {
			isWanted = false;
			clearInterval(timer);
			stream?.getTracks().forEach((track) => track.stop());
			context?.close();
			report({ testing: false, level: 0 });
		};
		stopTest = stop;
		report({ testing: true, level: 0 });
		try {
			const deviceId = chosenDevices.audioinput;
			stream = await navigator.mediaDevices.getUserMedia({ audio: deviceId ? { deviceId } : true });
			if (!isWanted) {
				stream.getTracks().forEach((track) => track.stop());
				return;
			}
			context = new AudioContext();
			if (chosenDevices.audiooutput) {
				await context.setSinkId?.(chosenDevices.audiooutput).catch(() => {});
			}
			const source = context.createMediaStreamSource(stream);
			const meter = context.createAnalyser();
			source.connect(meter);
			// Late enough to tell it from our own voice.
			source.connect(new DelayNode(context, { delayTime: 1, maxDelayTime: 1 })).connect(context.destination);
			const samples = new Float32Array(meter.fftSize);
			timer = setInterval(() => {
				meter.getFloatTimeDomainData(samples);
				const loudness = Math.sqrt(samples.reduce((sum, sample) => sum + sample * sample, 0) / samples.length);
				// Speech is around 0.05 to 0.2.
				report({ level: Math.min(1, Math.round(loudness * 500) / 100) });
			}, 100);
			reportDevices();
		} catch (error) {
			if (stopTest === stop) {
				testMicrophone(false);
				report({ error: deviceError('microphone', error) });
			}
		}
	}

	// --- How good the connection is ----------------------------------------------------------------

	let lastPackets = null;

	/** Reports the share of sound that got lost since the last call, and the time to the media server. */
	async function measure() {
		const current = room;
		if (!current) {
			return;
		}
		let received = 0;
		let lost = 0;
		let delay = null;
		const tracks = [current.localParticipant, ...current.remoteParticipants.values()]
			.flatMap((person) => [...person.trackPublications.values()])
			.map((publication) => publication.track)
			.filter(Boolean);
		for (const track of tracks) {
			(await track.getRTCStatsReport())?.forEach((entry) => {
				if (entry.type === 'inbound-rtp' && entry.kind === 'audio') {
					received += entry.packetsReceived;
					lost += entry.packetsLost;
				} else if (entry.type === 'candidate-pair' && entry.nominated && entry.currentRoundTripTime !== undefined) {
					delay = Math.round(entry.currentRoundTripTime * 1000);
				}
			});
		}
		if (current !== room) {
			return;
		}
		// People come and go, which can make the totals smaller.
		const newReceived = received - (lastPackets?.received ?? 0);
		const newLost = Math.max(0, lost - (lastPackets?.lost ?? 0));
		lastPackets = { received, lost };
		report({ quality: {
			loss: newReceived > 0 ? Math.round((newLost / (newReceived + newLost)) * 1000) / 10 : null,
			delay,
		} });
	}

	async function reportDevices() {
		// Browsers hide the names until the microphone was allowed once.
		const devices = (await navigator.mediaDevices?.enumerateDevices() ?? [])
			.filter((device) => device.kind in chosenDevices && device.deviceId && device.label);
		report({
			devices: devices.map(({ kind, deviceId, label }) => ({ kind, id: deviceId, label })),
			chosen: chosenDevices,
		});
	}

	for (const kind of Object.keys(chosenDevices)) {
		chosenDevices[kind] = localStorage.getItem(`offichat.${kind}`) ?? '';
	}

	// Called by autoload/voice.gd. The report function gets changes as JSON.
	return {
		listen(callback) {
			report = (change) => callback(JSON.stringify(change));
		},
		setMicrophone(on) {
			wanted.microphone = on;
			updateDevice('microphone');
		},
		setCamera(on) {
			wanted.camera = on;
			updateDevice('camera');
		},
		/** Names by person id, as JSON, for under the pictures and for calls. */
		setNames(json) {
			names = JSON.parse(json);
			window.offichatCameraView.setNames(names);
		},
		setDeafened(on) {
			deafened = on;
			applyHearing();
		},
		leave() {
			wanted.microphone = false;
			wanted.camera = false;
			deafened = false;
			lostScreen = false;
			disconnect();
		},
		// Phones can't share their screen from a web page.
		canShareScreen: () => Boolean(navigator.mediaDevices?.getDisplayMedia),
		shareScreen,
		changeScreen,
		setScreenSound,
		/** From 0 to 1, for the screen that we watch. Voices have their own. */
		setScreenVolume(volume) {
			preferences.screenVolume = volume;
			savePreferences();
			room?.remoteParticipants.forEach(applyVolume);
		},
		canPopOut: () => Boolean(document.pictureInPictureEnabled),
		popOut() {
			window.offichatScreenView.togglePopOut().catch((error) => console.warn('Voice:', error));
		},
		enlargeScreen: () => window.offichatScreenView.toggleFullscreen(),
		/** As JSON: {watched, own}, each [x, y, width, height] in parts of the page, or null for a window. */
		placeScreens: (json) => window.offichatScreenView.place(JSON.parse(json)),
		// The desktop app has the names for it, but no service behind them.
		canCaption: () => !window.offichatDesktop && window.offichatCaptions.isSupported(),
		/** Like "tr-TR": what we speak. */
		setLanguage(code) {
			language = code;
		},
		canRecord: () => window.offichatRecorder.isSupported(),
		setRecording,
		coverScreen: (on) => window.offichatScreenView.cover(on),
		/** 0 stops watching. The texts are for the window: its title, its buttons, and what it says out of reach. */
		watch(id, title, enlarge, close, away) {
			watch(id ? String(id) : '', { title, enlarge, close, away });
		},
		getPreferences: () => JSON.stringify(preferences),
		setPreference(name, on) {
			preferences[name] = on;
			savePreferences();
			if (name === 'screenQuality') {
				applyScreenQuality().catch((error) => console.warn('Voice:', error));
			}
			if (name === 'captions') {
				updateCaptions();
			}
			if (name === 'blur') {
				applyBlur().catch((error) => {
					console.warn('Voice:', error);
					report({ error: 'blur_failed' });
				});
			}
		},
		/** Where the people stand, as JSON: {id: [x, y]}, in parts of the page. Others go to the row on top. */
		placeCameras(json) {
			window.offichatCameraView.place(JSON.parse(json));
		},
		setPersonVolume(id, volume) {
			preferences.volumes[id] = volume;
			savePreferences();
			const participant = room?.remoteParticipants.get(String(id));
			if (participant) {
				applyVolume(participant);
			}
		},
		testMicrophone,
		measure,
		reportDevices,
		async useDevice(kind, id) {
			chosenDevices[kind] = id;
			localStorage.setItem(`offichat.${kind}`, id);
			try {
				await room?.switchActiveDevice(kind, id);
			} catch (error) {
				console.warn('Voice:', error);
				report({ error: 'device_failed' });
			}
		},
	};
}());
