// Voice in the browser. It runs beside the game and not in it, because browsers stop the game's loop while
// the tab is hidden, and people keep talking while they work in another tab.
//
// The server decides who hears whom. It says so on the game's own WebSocket, which this file listens to as
// well. The sound goes through a LiveKit media server. autoload/voice.gd is the game's side of this.
window.offichatVoice = (function () {
	'use strict';

	const LIVEKIT = 'vendor/livekit-client-2.26.3.js';
	const PASS = '{"t":"voicePass"';
	const HEARING = '{"t":"hearing"';

	let report = () => {};
	let room = null;
	let loading = null;
	// Raised whenever we join or leave, so that a slow join notices that it is no longer wanted.
	let visit = 0;
	let wantMicrophone = false;
	let microphoneWork = Promise.resolve();
	let deafened = false;
	// Person id to volume. Hearing always goes both ways, so these are also the people who may hear us.
	let hearing = new Map();
	const chosenDevices = { audioinput: '', audiooutput: '' };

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
			this.addEventListener('close', disconnect);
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
		// The media server enforces this: anyone who isn't on the list can't get our sound at all.
		room.localParticipant.setTrackSubscriptionPermissions(
			false, [...hearing.keys()].map((id) => ({ participantIdentity: id, allowAll: true })));
		room.remoteParticipants.forEach(applyVolume);
		reportSpeaking();
	}

	function applyVolume(participant) {
		participant.setVolume(deafened ? 0 : hearing.get(participant.identity) ?? 0);
	}

	// --- The connection to the media server ------------------------------------------------------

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
			await mine.connect(pass.url, pass.token);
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
			mine.remoteParticipants.forEach(applyVolume);
			report({ connected: true });
			updateMicrophone();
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
		const { Room, RoomEvent, AudioPresets } = window.LivekitClient;
		const created = new Room({
			webAudioMix: needsMixer(),
			audioCaptureDefaults: chosenDevices.audioinput ? { deviceId: chosenDevices.audioinput } : {},
			audioOutput: chosenDevices.audiooutput ? { deviceId: chosenDevices.audiooutput } : {},
			publishDefaults: { audioPreset: AudioPresets.speech },
		});
		created.on(RoomEvent.TrackSubscribed, (track) => {
			const element = track.attach();
			element.hidden = true;
			document.body.append(element);
		});
		created.on(RoomEvent.TrackUnsubscribed, (track) => track.detach().forEach((element) => element.remove()));
		created.on(RoomEvent.ParticipantConnected, applyVolume);
		created.on(RoomEvent.ActiveSpeakersChanged, reportSpeaking);
		// The browser ended the microphone itself: it was unplugged, or the permission was taken back.
		created.on(RoomEvent.LocalTrackUnpublished, () => {
			if (created === room && wantMicrophone) {
				wantMicrophone = false;
				report({ microphone: false, error: 'microphone_failed' });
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
		if (old) {
			old.remoteParticipants.forEach((participant) => participant.trackPublications.forEach(
				(publication) => publication.track?.detach().forEach((element) => element.remove())));
			old.disconnect();
			report({ connected: false, microphone: false, speaking: [] });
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
		report({
			speaking: room.activeSpeakers
				.map((participant) => participant.identity)
				.filter((id) => id === self || (hearing.has(id) && !deafened))
				.map(Number),
		});
	}

	// --- Our own microphone ----------------------------------------------------------------------

	/** One change at a time, because asking for permission can take as long as the person likes. */
	function updateMicrophone() {
		microphoneWork = microphoneWork.then(async () => {
			const current = room;
			if (!current || current.localParticipant.isMicrophoneEnabled === wantMicrophone) {
				return;
			}
			try {
				await current.localParticipant.setMicrophoneEnabled(wantMicrophone);
				if (current === room && current.localParticipant.isMicrophoneEnabled === wantMicrophone) {
					report({ microphone: wantMicrophone });
				}
			} catch (error) {
				console.warn('Voice:', error);
				wantMicrophone = false;
				if (current === room) {
					report({ microphone: false, error: microphoneError(error) });
				}
			}
		});
	}

	function microphoneError(error) {
		switch (error?.name) {
			case 'NotAllowedError':
				return 'microphone_blocked';
			case 'NotFoundError':
				return 'microphone_missing';
			default:
				return 'microphone_failed';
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
			wantMicrophone = on;
			updateMicrophone();
		},
		setDeafened(on) {
			deafened = on;
			applyHearing();
		},
		leave() {
			wantMicrophone = false;
			deafened = false;
			disconnect();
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
