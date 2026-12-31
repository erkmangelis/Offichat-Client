'use strict';

/**
 * Push to talk while another program is in front. The system tells us about every key and mouse button, so we
 * only listen when a key was chosen. We compare each one with that key, and keep or send none of the others.
 */
class TalkKey {
	/** hook is uiohook-napi, or a stand-in in the tests. */
	constructor(hook, names, onChange) {
		this._hook = hook;
		this._names = names;
		this._onChange = onChange;
		this._key = null;
		this._isDown = false;
		this._isListening = false;
		this._waiting = null;
		hook.on('keydown', (event) => this._handle('key', event.keycode, true));
		hook.on('keyup', (event) => this._handle('key', event.keycode, false));
		hook.on('mousedown', (event) => this._handle('button', event.button, true));
		hook.on('mouseup', (event) => this._handle('button', event.button, false));
	}

	/** {kind, code, name}, or null for none. */
	use(key) {
		this._release();
		this._key = key;
		this._listen();
	}

	/** Waits for the next key or side button of the mouse. Null when it was called off. */
	read() {
		this.stopReading();
		this._release();
		return new Promise((resolve) => {
			this._waiting = resolve;
			this._listen();
		});
	}

	stopReading() {
		this._answer(null);
	}

	stop() {
		this._key = null;
		this.stopReading();
		this._release();
		this._listen();
	}

	_listen() {
		const wanted = Boolean(this._key || this._waiting);
		if (wanted === this._isListening) {
			return;
		}
		this._isListening = wanted;
		if (wanted) {
			this._hook.start();
		} else {
			this._hook.stop();
		}
	}

	_answer(key) {
		const waiting = this._waiting;
		this._waiting = null;
		waiting?.(key);
		this._listen();
	}

	_release() {
		if (this._isDown) {
			this._isDown = false;
			this._onChange(false);
		}
	}

	_handle(kind, code, isDown) {
		if (this._waiting) {
			// The left, right and middle buttons are needed for everything else.
			if (isDown && (kind === 'key' || code > 3)) {
				const name = kind === 'key' ? this._names[code] ?? `#${code}` : `Mouse ${code}`;
				this._answer({ kind, code, name });
			}
			return;
		}
		// A key that is held is reported again and again.
		if (this._key?.kind !== kind || this._key.code !== code || this._isDown === isDown) {
			return;
		}
		this._isDown = isDown;
		this._onChange(isDown);
	}
}

module.exports = { TalkKey };
