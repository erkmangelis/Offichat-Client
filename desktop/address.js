'use strict';

const LOCAL = ['localhost', '127.0.0.1', '[::1]'];

/** The origin of what somebody typed, or null. Microphones only work with https or on this computer. */
function readAddress(text) {
	const typed = String(text).trim();
	const host = typed.split(/[:/]/)[0];
	const full = /^[a-z]+:\/\//i.test(typed) ? typed : `${LOCAL.includes(host) ? 'http' : 'https'}://${typed}`;
	let url;
	try {
		url = new URL(full);
	} catch {
		return null;
	}
	const isSafe = url.protocol === 'https:' || (url.protocol === 'http:' && LOCAL.includes(url.hostname));
	return typed && isSafe ? url.origin : null;
}

/** Whether an address belongs to the office that we opened. */
function isOurs(address, origin) {
	try {
		return new URL(address).origin === origin;
	} catch {
		return false;
	}
}

module.exports = { readAddress, isOurs };
