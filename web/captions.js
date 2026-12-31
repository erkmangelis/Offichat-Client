// Turns what we say into text with the browser's own speech recognition. Chrome sends the sound to Google for
// that and Safari may send it to Apple, so it only runs when the person asked for it.
window.offichatCaptions = (function () {
	'use strict';

	const Recognition = window.SpeechRecognition ?? window.webkitSpeechRecognition;
	// Often enough to follow, and not a message for each word.
	const EVERY_MS = 600;

	let recognition = null;

	/** Calls onText(text, isFinal), and onError once when the browser refuses. */
	function start(language, onText, onError) {
		if (recognition) {
			return;
		}
		const mine = new Recognition();
		recognition = mine;
		mine.lang = language;
		mine.continuous = true;
		mine.interimResults = true;
		let lastSent = 0;
		mine.addEventListener('result', (event) => {
			for (let i = event.resultIndex; i < event.results.length; i += 1) {
				const text = event.results[i][0].transcript.trim();
				const { isFinal } = event.results[i];
				if (mine === recognition && text && (isFinal || Date.now() - lastSent > EVERY_MS)) {
					lastSent = Date.now();
					onText(text, isFinal);
				}
			}
		});
		mine.addEventListener('error', ({ error }) => {
			// "no-speech" and "aborted" are normal.
			if (mine === recognition && ['not-allowed', 'service-not-allowed', 'language-not-supported', 'audio-capture'].includes(error)) {
				stop();
				onError();
			}
		});
		// Browsers end it after a silence.
		mine.addEventListener('end', () => setTimeout(() => {
			if (mine === recognition) {
				mine.start();
			}
		}, 300));
		mine.start();
	}

	function stop() {
		const old = recognition;
		recognition = null;
		old?.stop();
	}

	return { isSupported: () => Boolean(Recognition), start, stop };
}());
