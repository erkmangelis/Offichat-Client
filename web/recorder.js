// Records voices into a file on this computer. voice.js says whose voices may be in it.
window.offichatRecorder = (function () {
	'use strict';

	// Safari only knows the second one.
	const TYPES = ['audio/webm;codecs=opus', 'audio/mp4'];

	let context = null;
	let output = null;
	let recorder = null;
	let parts = [];
	// Person id to {track, source} of everyone in the recording right now.
	const voices = new Map();

	function warnBeforeLeaving(event) {
		event.preventDefault();
	}

	function save() {
		const type = recorder.mimeType;
		const time = new Date(Date.now() - new Date().getTimezoneOffset() * 60_000);
		const link = document.createElement('a');
		link.href = URL.createObjectURL(new Blob(parts, { type }));
		link.download = `offichat-${time.toISOString().slice(0, 16).replace(/[T:]/g, '-')}.${type.includes('mp4') ? 'm4a' : 'webm'}`;
		link.click();
		setTimeout(() => URL.revokeObjectURL(link.href), 60_000);
		parts = [];
	}

	return {
		isSupported: () => Boolean(window.MediaRecorder && TYPES.some((type) => MediaRecorder.isTypeSupported(type))),
		start() {
			context = new AudioContext();
			output = context.createMediaStreamDestination();
			// Silence, so that the recording also goes on while nobody has their microphone on.
			const silence = new ConstantSourceNode(context, { offset: 0 });
			silence.connect(output);
			silence.start();
			recorder = new MediaRecorder(output.stream, {
				mimeType: TYPES.find((type) => MediaRecorder.isTypeSupported(type)),
			});
			recorder.addEventListener('dataavailable', (event) => parts.push(event.data));
			recorder.addEventListener('stop', save);
			recorder.start(1000);
			window.addEventListener('beforeunload', warnBeforeLeaving);
		},
		/** Person id to MediaStreamTrack. Replaces the voices from before. */
		setVoices(tracks) {
			for (const [id, voice] of voices) {
				if (tracks.get(id) !== voice.track) {
					voice.source.disconnect();
					voices.delete(id);
				}
			}
			for (const [id, track] of tracks) {
				if (!voices.has(id)) {
					const source = context.createMediaStreamSource(new MediaStream([track]));
					source.connect(output);
					voices.set(id, { track, source });
				}
			}
		},
		/** The browser then saves the file like a download. */
		stop() {
			window.removeEventListener('beforeunload', warnBeforeLeaving);
			recorder.stop();
			voices.clear();
			context.close();
		},
	};
}());
