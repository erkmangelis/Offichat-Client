// Voice in the browser. It runs beside the game and not in it, because browsers stop the game's loop while
// the tab is hidden, and people keep talking while they work in another tab.
//
// The server decides who hears whom. It says so on the game's own WebSocket, which this file listens to as
// well. The sound goes through a LiveKit media server. autoload/voice.gd is the game's side of this.
//
// Shared screens and cameras take the same way and follow the same rule. screen_view.js and
// camera_view.js show them.
window.offichatVoice = (function () {
	'use strict';

	const LIVEKIT = 'vendor/livekit-client-2.26.3.js';
	const PASS = '{"t":"voicePass"';
	const HEARING = '{"t":"hearing"';
	// What LiveKit calls them.
	const DEVICES = {
		microphone: { isEnabled: 'isMicrophoneEnabled', setEnabled: 'setMicrophoneEnabled' },
		camera: { isEnabled: 'isCameraEnabled', setEnabled: 'setCameraEnabled' },
	};

	let report = () => {};
	let room = null;
	let loading = null;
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
	// Person id to volume. Hearing always goes both ways, so these are also the people who may hear us.
	let hearing = new Map();
	const chosenDevices = { audioinput: '', audiooutput: '', videoinput: '' };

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
				if (event.data.startsWith(PASS)) {
					join(JSON.parse(event.data));
				} else if (event.data.startsWith(HEARING)) {
					setHearing(JSON.parse(event.data).people);
				}
			});
			// Without the server nobody knows who may hear us. The game joins again when it is back.
			this.addEventListener('close', () => {
				lostScreen ||= Boolean(room?.localParticipant.isScreenShareEnabled);
				disconnect();
			});
		}
	};

	function setHearing(people) {
		hearing = new Map(people.map((person) => [String(person.id), person.volume]));
		applyHearing();
	}

	function applyHearing() {
		if (!room) {
			return;
		}
		// The media server enforces this: anyone who isn't on the list can't get our sound or pictures at all.
		room.localParticipant.setTrackSubscriptionPermissions(
			false, [...hearing.keys()].map((id) => ({ participantIdentity: id, allowAll: true })));
		room.remoteParticipants.forEach(applyVolume);
		reportSpeaking();
		reportScreens();
		reportCameras();
	}

	function applyVolume(participant) {
		participant.setVolume(deafened ? 0 : hearing.get(participant.identity) ?? 0);
	}

	// --- The connection to the media server ------------------------------------------------------

	/** Everything but screens, which wait until somebody watches them. */
	function fetchTrack(publication) {
		if (publication.source !== 'screen_share') {
			publication.setSubscribed(true);
		}
	}

	function loadLiveKit() {
		loading ??= new Promise((resolve, reject) => {
			const script = document.createElement('script');
			script.src = LIVEKIT;
			script.onload = resolve;
			script.onerror = () => {
				loading = null;
				script.remove();
				reject(new Error('LiveKit did not load'));
			};
			document.head.append(script);
		});
		return loading;
	}

	async function join(pass) {
		disconnect();
		const thisVisit = visit;
		let mine = null;
		try {
			await loadLiveKit();
			if (thisVisit !== visit) {
				return;
			}
			mine = createRoom();
			room = mine;
			// Before connecting, so that there is no moment at which everyone could hear us.
			applyHearing();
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

	function createRoom() {
		const { Room, RoomEvent, AudioPresets, VideoPresets } = window.LivekitClient;
		const created = new Room({
			webAudioMix: needsMixer(),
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
		created.on(RoomEvent.TrackPublished, (publication) => {
			fetchTrack(publication);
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
			const element = track.attach();
			if (track.kind === 'audio') {
				element.hidden = true;
				document.body.append(element);
			} else if (participant.identity === watched) {
				window.offichatScreenView.show(element, watchedTexts, () => watch(''));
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
				report({ sharing: false });
			} else if (wanted[publication.source]) {
				wanted[publication.source] = false;
				report({ [publication.source]: false, error: `${publication.source}_failed` });
				reportCameras();
			}
		});
		return created;
	}

	/** iPhones ignore the volume of an audio element, so there the sound has to go through a mixer. */
	function needsMixer() {
		const probe = document.createElement('audio');
		probe.volume = 0.5;
		return probe.volume !== 0.5;
	}

	function disconnect() {
		visit += 1;
		hearing = new Map();
		const old = room;
		room = null;
		watched = '';
		window.offichatScreenView.hide();
		window.offichatCameraView.show([]);
		if (old) {
			old.remoteParticipants.forEach((participant) => participant.trackPublications.forEach(
				(publication) => publication.track?.detach().forEach((element) => element.remove())));
			old.disconnect();
			report({ connected: false, microphone: false, camera: false, speaking: [], sharing: false, screens: [], watching: 0 });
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

	// --- Screens ---------------------------------------------------------------------------------

	function screenOf(id) {
		return room?.remoteParticipants.get(id)?.getTrackPublication('screen_share');
	}

	/** Tells the game whose screens we could watch, and stops watching one that is gone. */
	function reportScreens() {
		if (!room) {
			return;
		}
		const screens = [...hearing.keys()].filter(screenOf);
		if (watched && !screens.includes(watched)) {
			watch('');
		}
		report({ screens: screens.map(Number) });
	}

	function watch(id, texts) {
		if (id === watched) {
			return;
		}
		screenOf(watched)?.setSubscribed(false);
		window.offichatScreenView.hide();
		watched = screenOf(id) ? id : '';
		watchedTexts = texts;
		screenOf(watched)?.setSubscribed(true);
		report({ watching: Number(watched) });
	}

	async function shareScreen(on) {
		const current = room;
		if (!current) {
			return;
		}
		try {
			// The browser asks which screen or window it should be.
			await current.localParticipant.setScreenShareEnabled(on, { contentHint: 'detail' });
			if (current === room) {
				report({ sharing: current.localParticipant.isScreenShareEnabled });
			}
		} catch (error) {
			// Closing the browser's question is an answer too, and not a mistake. When the computer itself
			// forbids it, browsers say "by system".
			const isCancelled = error?.name === 'NotAllowedError' && !/system/i.test(error.message);
			if (!isCancelled) {
				console.warn('Voice:', error);
				report({ error: error?.name === 'NotAllowedError' ? 'screen_blocked' : 'screen_failed' });
			}
		}
	}

	// --- Cameras ---------------------------------------------------------------------------------

	/** Shows our own camera and those of the people around us. */
	function reportCameras() {
		if (!room) {
			return;
		}
		const people = [room.localParticipant, ...[...hearing.keys()].map((id) => room.remoteParticipants.get(id))];
		window.offichatCameraView.show(people.flatMap((person) => {
			const camera = person?.getTrackPublication('camera');
			return camera?.track && !camera.isMuted
				? [{ id: person.identity, track: camera.track, isOwn: person === room.localParticipant }]
				: [];
		}));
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
				await current.localParticipant[setEnabled](wanted[kind]);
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
		});
	}

	function deviceError(kind, error) {
		switch (error?.name) {
			case 'NotAllowedError':
				return `${kind}_blocked`;
			case 'NotFoundError':
				return `${kind}_missing`;
			default:
				return `${kind}_failed`;
		}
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
		/** Names by person id, as JSON, for under the pictures. */
		setNames(json) {
			window.offichatCameraView.setNames(JSON.parse(json));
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
		/** 0 stops watching. The texts are for the buttons of the window. */
		watch(id, title, enlarge, close) {
			watch(id ? String(id) : '', { title, enlarge, close });
		},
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
